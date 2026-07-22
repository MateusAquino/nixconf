{ ... }: {
  flake.nixosModules.dconf = { ... }: {
    programs.dconf = {
      enable = true;

      profiles.user.databases = [
        {
          lockAll = true;
          settings = {
            "io/github/celluloid-player/celluloid" = {
              draggable-video-area-enable = true;
              always-append-to-playlist = true;
              autofit-enable = true;
              csd-enable = true;
            };
            "io/github/celluloid-player/celluloid/window-state" = {
              show-controls = true;
            };
          };
        }
      ];
    };
  };
}
