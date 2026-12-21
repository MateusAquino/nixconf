{ inputs, ... }:
let
  # Features used by `nix run .#secretspec` during setup. Individual hosts
  # choose their own smaller set through `dotfiles.secretspec.features`.
  setupFeatures = [
    "cli"
    "age"
    "bw"
    "bws"
    "doppler"
    "infisical"
    "openbao"
    "sops"
    "vault"
  ];

  secretspecPackage =
    pkgs: features:
    inputs.secretspec.packages.${pkgs.stdenv.hostPlatform.system}.default.override {
      buildFeatures = features;
    };
in
{
  flake.nixosModules.nixos =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.dotfiles.secretspec;
      externalProvider = "/var/lib/secretspec/provider.toml";

      providerFile =
        provider:
        pkgs.writeText "secretspec-provider.toml" (
          ''
            [project]
            name = "dotfiles-provider"
            revision = "1.0"
            require_reason = false

            [providers.storage]
            uri = ${builtins.toJSON provider.uri}
          ''
          + lib.optionalString (provider.credentials != { }) (
            "\n[providers.storage.credentials]\n"
            + lib.concatStringsSep "\n" (
              lib.mapAttrsToList (name: source: "${name} = ${builtins.toJSON source}") provider.credentials
            )
          )
          + "\n\n[profiles]\n"
        );

      providerSources =
        if cfg.provider == null then
          [
            "${../secretspec.toml}"
            externalProvider
          ]
        else
          [
            "${../secretspec.toml}"
            (providerFile cfg.provider)
          ];

      # The wrapper keeps the checked-in manifest generic. Hosts either point at
      # /var/lib/secretspec/provider.toml (provider URI outside the repository) or set
      # dotfiles.secretspec.provider inline (provider URI in the host config).
      manifest = pkgs.writeText "secretspec.toml" ''
        [project]
        name = "dotfiles"
        revision = "1.0"
        require_reason = false
        extends = ${builtins.toJSON providerSources}

        [profiles]
      '';
    in
    {
      imports = [ inputs.secretspec.nixosModules.default ];

      options.dotfiles.secretspec = {
        features = lib.mkOption {
          type = lib.types.listOf lib.types.str;
          default = [
            "cli"
            "bws"
          ];
          description = ''
            Cargo features compiled into the SecretSpec package for this host.
            Add provider features here when selecting a different provider.
          '';
        };

        extraPackages = lib.mkOption {
          type = lib.types.listOf lib.types.package;
          default = [ ];
          description = ''
            Provider CLI packages made available to the SecretSpec refresh
            service on this host, for example `pkgs.bws` or `pkgs.sops`.
          '';
        };

        provider = lib.mkOption {
          type = lib.types.nullOr (
            lib.types.submodule {
              options = {
                uri = lib.mkOption {
                  type = lib.types.str;
                };
                credentials = lib.mkOption {
                  type = lib.types.attrsOf lib.types.str;
                  default = { };
                  description = "Credential name to SecretSpec credential source.";
                };
              };
            }
          );
          default = null;
          description = ''
            Provider alias embedded in Nix. Leave null to read the provider URI
            and credential wiring from /var/lib/secretspec/provider.toml at runtime.
            Setting this puts the URI in the Nix store and the host config.
          '';
        };
      };

      config = {
        assertions = [
          {
            assertion =
              cfg.provider == null
              || lib.all (name: builtins.match "[A-Za-z0-9_-]+" name != null) (
                builtins.attrNames cfg.provider.credentials
              );
            message = "dotfiles.secretspec.provider credential names must contain only letters, digits, _ or -";
          }
        ];

        # The token is rendered from the configured provider at refresh time.
        # Keep it out of /etc/nix/nix.conf (world-readable). The daemon can read
        # the root-only template directly; the user's Nix client cannot traverse
        # the generation directory, so nix-access-tokens.service publishes a
        # group-readable copy. The flake fetcher calls api.github.com from the
        # client, so giving the token only to the daemon is not enough.
        systemd.services.nix-daemon.environment.NIX_CONFIG =
          "!include ${config.services.secretspec.templates.nix-access-tokens.path}";

        services.secretspec = {
          enable = true;
          package = secretspecPackage pkgs cfg.features;
          manifest = manifest;
          profile = "default";
          useSystemdActivation = true;
          extraPackages = cfg.extraPackages;

          secrets.GITHUB_TOKEN = {
            mode = "0400";
          };

          secrets.GPG_PRIVATE_KEY = {
            mode = "0400";
            required = false;
          };

          templates.nix-access-tokens = {
            content = "access-tokens = github.com=${config.services.secretspec.secrets.GITHUB_TOKEN.placeholder}\n";
            # The Nix client runs as the logged-in user, not as root. The
            # SecretSpec generation directory itself is root-only, so the
            # service below publishes this one file outside it.
            owner = "root";
            group = "users";
            mode = "0440";
            units = [
              "nix-daemon.service"
              "nix-access-tokens.service"
            ];
          };
        };

        # SecretSpec keeps /run/secretspec/current under a root-only generation
        # directory. The Nix client runs as the user, so expose just the
        # rendered access-tokens file at a stable, group-readable path.
        systemd.services.nix-access-tokens = {
          description = "Publish the SecretSpec GitHub token for Nix clients";
          wantedBy = [ "multi-user.target" ];
          wants = [ "secretspec.service" ];
          after = [ "secretspec.service" ];
          serviceConfig = {
            Type = "oneshot";
            RemainAfterExit = true;
            UMask = "0077";
            ExecStart = pkgs.writeShellScript "nix-access-tokens" ''
              set -eu
              src=/run/secretspec/current/templates/nix-access-tokens
              dst=/run/nix-access-tokens
              [ -r "$src" ] || exit 0
              tmp="$dst.tmp"
              ${pkgs.coreutils}/bin/install -m 0440 -o root -g users "$src" "$tmp"
              ${pkgs.coreutils}/bin/mv -f "$tmp" "$dst"
            '';
          };
        };

        nix.settings.max-jobs = 8;
        nix.settings.cores = 2;

        environment.systemPackages = with pkgs; [
          libdisplay-info
          efibootmgr
          obs-studio
          hyprpicker
          mesa-demos
          celluloid
          nix-tree
          usbutils
          nixfmt
          ffmpeg
          devenv
          pinta
          nixd
          jq
        ];

        programs = {
          gpu-screen-recorder.enable = true;

          nix-ld = {
            enable = true;
            libraries = with pkgs; [
              libxtst
            ];
          };
        };

        services.teamviewer.enable = false;

        environment.sessionVariables = {
          ERL_AFLAGS = "-kernel shell_history enabled";
          # Make flake updates authenticated for the user's Nix client too.
          # Missing includes are ignored by Nix, so this is safe before the
          # first SecretSpec refresh.
          NIX_CONFIG = "!include /run/nix-access-tokens";
        };

        nix.gc = {
          automatic = true;
          dates = "*-*-* 21:00:00"; # every night at 21:00
          options = "--delete-older-than 7d";
        };

        nix.settings.experimental-features = [
          "nix-command"
          "flakes"
        ];

        system.activationScripts.binbash.text = "ln -sf /run/current-system/sw/bin/bash /bin/bash";
      };
    };

  perSystem = { pkgs, ... }: {
    packages.secretspec = secretspecPackage pkgs setupFeatures;

    apps.setup = {
      type = "app";
      program = pkgs.writeShellApplication {
        name = "nixconf-setup";
        runtimeInputs = [
          pkgs.coreutils
          pkgs.age
          pkgs.diffutils
          pkgs.findutils
          pkgs.gawk
          pkgs.git
          pkgs.gnugrep
          pkgs.gnupg
          pkgs.gnused
          pkgs.gum
          pkgs.jq
          pkgs.micro
          pkgs.pinentry-curses
          pkgs.sops
          pkgs.nix
          pkgs.nixos-install-tools
          pkgs.util-linux
        ];
        text = builtins.readFile ../scripts/setup.sh;
      };
    };
  };
}
