{ self, ... }: {
  flake.nixosModules.winsur-white =
    { pkgs, ... }:
    let
      cursor-WinSur-white = pkgs.runCommand "winsur-white" { } ''
        mkdir -p $out/share/icons/WinSur-white
        tar -xvf "${self}/assets/user/cursors/WinSur-white-cursors.tar.gz" -C $out/share/icons/WinSur-white --strip-components=1
      '';

      defaultCursor = pkgs.writeTextDir "share/icons/default/index.theme" ''
        [Icon Theme]
        Inherits=WinSur-white
      '';

    in
    {
      environment = {
        systemPackages = [
          cursor-WinSur-white
          defaultCursor
        ];
        pathsToLink = [ "/share/icons" ];
        variables.XCURSOR_THEME = "WinSur-white";
        sessionVariables.XCURSOR_THEME = "WinSur-white";
        sessionVariables.XCURSOR_PATH = [ "/run/current-system/sw/share/icons" ];
      };

      services.displayManager.noctalia-greeter.settings.cursor = {
        theme = "WinSur-white";
        package = cursor-WinSur-white;
      };

      programs.dconf = {
        profiles.user.databases = [
          {
            lockAll = true;
            settings = {
              "org/gnome/desktop/interface" = {
                cursor-theme = "WinSur-white";
              };
            };
          }
        ];
      };
    };
}
