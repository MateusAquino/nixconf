{ self, ... }: {
  flake.nixosModules.plymouth =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      config = lib.mkIf (!config.display.isVM) {
        boot = {
          plymouth = {
            enable = true;
            theme = "nixos-mac-style";
            themePackages = [
              (pkgs.stdenv.mkDerivation {
                pname = "nixos-mac-style";
                version = "1.0";
                src = "${self}/assets/system/plymouth-theme";
                installPhase = ''
                  dir=$out/share/plymouth/themes/nixos-mac-style
                  mkdir -p $dir
                  cp -r * $dir/
                  find $dir -type f \( -name "*.plymouth" -o -name "*.script" \) \
                    -exec sed -i "s|/usr/share/plymouth/themes/nixos-mac-style|$dir|g" {} +
                '';
              })
            ];
          };

          consoleLogLevel = 3;

          kernelParams = [
            "quiet"
            "splash"
            "rd.udev.log_level=3"
            "rd.systemd.show_status=auto"
          ]
          ++ lib.mapAttrsToList (
            name: monitor:
            "video=${name}:${toString monitor.width}x${toString monitor.height}@${toString monitor.intRefresh}"
          ) config.display.monitors;
        };
      };
    };
}
