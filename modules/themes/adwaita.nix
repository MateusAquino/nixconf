{ ... }: {
  flake.nixosModules.adwaita = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      adwaita-icon-theme
    ];

    environment.pathsToLink = [
      "/share/applications"
      "/share/icons"
    ];

    programs.dconf = {
      profiles.user.databases = [
        {
          lockAll = true;
          settings = {
            "org/gnome/desktop/interface" = {
              icon-theme = "Adwaita";
              gtk-theme = "Adwaita";
            };
          };
        }
      ];
    };
  };
}
