{ self, ... }: {
  flake.nixosModules.limine =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      gawk = "${pkgs.gawk}/bin/awk";
      grep = "${pkgs.gnugrep}/bin/grep";
      bootctl = "${pkgs.systemd}/bin/bootctl";
      primary = config.display.monitors.${config.display.primary};
    in
    {
      config = lib.mkIf (!config.display.isVM) {
        boot.loader.systemd-boot.enable = lib.mkForce false;

        boot.loader.limine.enable = true;
        boot.loader.limine.maxGenerations = 3;
        boot.loader.limine.style.wallpapers = [
          "${self}/assets/system/limine/wallpaper.png"
        ];

        boot.loader.limine = {
          resolution = "${toString primary.width}x${toString primary.height}";

          extraConfig = ''
            firmware_logo: yes
            remember_last_entry: yes
          '';
        };

        # Auto Scan Windows 11 if present (plus avoid adding twice)
        system.activationScripts.limine.text = ''
          partuuid=$(
            ${bootctl} status 2>/dev/null |
            ${grep} -B1 'EFI/Microsoft/Boot/bootmgfw.efi' |
            ${grep} Partition |
            ${gawk} -F/ '{print $NF}'
          )

          if [ -n "$partuuid" ] &&
             ! ${grep} -q '^/Windows 11$' /boot/limine/limine.conf; then
            cat >> /boot/limine/limine.conf <<EOF

          /Windows 11
          protocol: efi
          path: uuid($partuuid):/EFI/Microsoft/Boot/bootmgfw.efi
          EOF
          fi
        '';
      };
    };
}
