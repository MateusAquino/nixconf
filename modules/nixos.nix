{ ... }: {
  flake.nixosModules.nixos = { pkgs, ... }: {
    nix.settings.max-jobs = 2;
    nix.settings.access-tokens = [
      "github.com=ghp_xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx" # TODO: MOVE TO SECRETS
    ];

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
}
