{ inputs, ... }: {
  flake.nixosModules.git =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      programs.git = {
        enable = lib.mkForce true;
        lfs.enable = true;

        config = {
          credential.helper = "store";
          init.defaultBranch = "main";
          pull.rebase = true;
          core.editor = "nano";
          user = {
            name = config.gitSetup.user.name;
            email = config.gitSetup.user.email;
          };
        }
        // lib.optionalAttrs config.gitSetup.signing.enable {
          commit.gpgsign = true;
          tag.gpgsign = true;
          gpg.program = "${pkgs.gnupg}/bin/gpg";
        }
        // lib.optionalAttrs (
          config.gitSetup.signing.enable && config.gitSetup.signing.key != ""
        ) {
          user.signingkey = config.gitSetup.signing.key;
        };
      };

      assertions = lib.optional config.gitSetup.signing.enable {
        assertion = config.programs.gnupg.agent.enable;
        message = "gitSetup.signing.enable requires the gpg feature (dotfiles.features.gpg)";
      };
    };

  perSystem = { pkgs, ... }: {
    packages.git = inputs.wrappers.lib.wrapPackage {
      inherit pkgs;
      package = pkgs.git;
      env = rec {
        GIT_AUTHOR_NAME = "MateusAquino";
        GIT_AUTHOR_EMAIL = "mateusaqb@gmail.com";
        GIT_COMMITTER_NAME = GIT_AUTHOR_NAME;
        GIT_COMMITTER_EMAIL = GIT_AUTHOR_EMAIL;
      };
    };
  };
}
