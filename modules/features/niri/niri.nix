{ self, ... }:
{
  flake.nixosModules.niri =
    {
      pkgs,
      config,
      lib,
      ...
    }:
    let
      generatedOutputs = lib.concatStringsSep "\n\n" (
        lib.mapAttrsToList (name: monitor: ''
          output "${name}" {
            mode "${toString monitor.width}x${toString monitor.height}@${toString monitor.floatRefresh}"
            scale ${toString monitor.scale}

            ${lib.optionalString (monitor.position != null) ''
              position x=${toString monitor.position.x} y=${toString monitor.position.y}
            ''}
          }
        '') config.display.monitors
      );

      generatedConfig = ''
        input {
          keyboard {
            xkb {
              layout "${config.services.xserver.xkb.layout}"
              variant "${config.services.xserver.xkb.variant}"
            }
          }
        }

        ${generatedOutputs}
      '';

      niriBase = pkgs.niri;
      niriPackage = pkgs.symlinkJoin {
        pname = "${niriBase.pname}-wrapped";
        inherit (niriBase) version;

        paths = [ niriBase ];

        # Preserve NixOS session registration metadata.
        passthru = (niriBase.passthru or { }) // {
          unwrapped = niriBase;
        };

        # Patch for import-environment deprecation warning. The lines below may be
        # removed once the issue is fixed:
        # GitHub Issue: https://github.com/niri-wm/niri/issues/254
        postBuild = ''
          # Replace only the session script, leaving the compositor untouched.
          rm "$out/bin/niri-session"
          cp -p ${niriBase}/bin/niri-session "$out/bin/niri-session"

          # Avoid the systemd import-environment deprecation warning.
          substituteInPlace "$out/bin/niri-session" \
            --replace-fail 'systemctl --user import-environment' \
            'systemctl --user import-environment $(printenv | cut -d"=" -f1 | tr "\n" " ")'
        '';
      };
    in
    {
      systemd.tmpfiles.rules =
        with self.tmpfiles;
        install config.normalUsers [
          (directory ".config/niri" [
            (touch 0644 "noctalia.kdl")
            (seed 0644 ./config.kdl)
            (enforceContent 0644 generatedConfig "host.kdl")
          ])
        ];

      programs.niri = {
        enable = true;
        package = niriPackage;
      };
    };

  perSystem = { pkgs, ... }: {
    apps.export-niri = {
      type = "app";
      program = pkgs.writeShellApplication {
        name = "export-niri";
        text = ''
          set -euo pipefail
          out="/etc/nixos/modules/features/niri/config.kdl"
          cp ~/.config/niri/config.kdl $out

          echo "Exported Niri config to:"
          echo "  $out"
        '';
      };
    };
  };
}
