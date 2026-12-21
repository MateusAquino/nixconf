{ self, inputs, ... }:
{
  flake.nixosModules.umbriel =
    {
      pkgs,
      config,
      lib,
      ...
    }:
    let
      umbrielBase = inputs.umbriel.packages.${pkgs.stdenv.hostPlatform.system}.default;
      # Add Alt+right-drag as an alternative interactive resize gesture while
      # preserving the built-in Mod+right-drag behavior.
      # This is a temporary workaround until Umbriel supports configurable gestures.
      umbrielPackage = umbrielBase.overrideAttrs (old: {
        nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.patch ];
        postPatch = (old.postPatch or "") + ''
          patch -p1 < ${./alt-right-resize.patch}
        '';
      });
      umbrielPortal =
        inputs.umbriel.packages.${pkgs.stdenv.hostPlatform.system}.xdg-desktop-portal-umbriel;

      generatedOutputs = lib.concatStringsSep "\n" (
        lib.mapAttrsToList (name: monitor: ''
          [output."${name}"]
          mode = "${toString monitor.width}x${toString monitor.height}@${toString monitor.floatRefresh}"
          scale = ${toString monitor.scale}
          ${lib.optionalString (monitor.position != null) ''
            position = [ ${toString monitor.position.x}, ${toString monitor.position.y} ]
          ''}
          ${lib.optionalString (name == config.display.primary) ''
            focus_at_startup = true
          ''}
        '') config.display.monitors
      );

      generatedConfig = ''
        [general]
        ${lib.optionalString (config.display.primary != "") ''
          xwayland_primary_output = "${config.display.primary}"
        ''}

        [input.keyboard]
        layout = "${config.services.xserver.xkb.layout}"
        variant = "${config.services.xserver.xkb.variant}"

        ${generatedOutputs}
      '';
    in
    {
      programs.umbriel = {
        enable = true;
        package = umbrielPackage;
        portalPackage = umbrielPortal;
      };

      nix.settings = {
        extra-substituters = [ "https://noctalia.cachix.org" ];
        extra-trusted-public-keys = [
          "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
        ];
      };

      systemd.tmpfiles.rules =
        with self.tmpfiles;
        install config.normalUsers [
          (directory ".config/umbriel" [
            (seed 0644 ./config.toml)
            (enforceContent 0644 generatedConfig "host.toml")
          ])
        ];
    };

  perSystem = { pkgs, ... }: {
    apps.export-umbriel = {
      type = "app";
      program = pkgs.writeShellApplication {
        name = "export-umbriel";
        text = ''
          set -euo pipefail
          out="/etc/nixos/modules/features/umbriel/config.toml"
          cp ~/.config/umbriel/config.toml "$out"

          echo "Exported Umbriel config to:"
          echo "  $out"
        '';
      };
    };
  };
}
