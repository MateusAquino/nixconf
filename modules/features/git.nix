{ inputs, ... }: {
  flake.nixosModules.git = { config, lib, ... }: {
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
        # commit.gpgsign = config.gitSetup.signing.enable;
        # tag.gpgsign = config.gitSetup.signing.enable;
        # user.signingkey = config.gitSetup.signing.key;
      };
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
