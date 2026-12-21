{ self, inputs, ... }: {
  flake.nixosModules.noctalia = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [ self.packages.${system}.noctalia ];

    networking.networkmanager.enable = true;
    hardware.bluetooth.enable = true;
    services.power-profiles-daemon.enable = true;
    services.upower.enable = true;

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".config/noctalia" [
          (seed 0644 ./config.toml)

          (directory "templates" [
            (enforce 0644 "${self}/assets/user/templates/current-theme.fish")
          ])

          (directory "lockscreen" [
            (enforce 0644 "${self}/assets/user/lockscreen/nixos.png")
            (enforce 0644 "${self}/assets/user/lockscreen/placeholder.jpg")
          ])
        ])

        (directory "Pictures" [
          (seed 0644 "${self}/assets/user/PFP.png")

          (directory "Screenshots" [ ])

          (directory "Wallpapers" [
            (seedAs 0644 "${self}/assets/user/wallpapers/dark.png" "dark-wallpaper.png")
            (seedAs 0644 "${self}/assets/user/wallpapers/light.png" "light-wallpaper.png")
          ])
        ])
      ];

    systemd.user.services.noctalia-config = {
      description = "Customize Noctalia config";
      wantedBy = [ "multi-user.target" ];
      after = [ "systemd-tmpfiles-setup.service" ];
      serviceConfig.Type = "oneshot";
      path = [ pkgs.gnused ];

      script = ''
        "sed" -Ei \
          's/title = "USER : .*?"/title = "USER : '$USER'"/' \
          "$HOME/.config/noctalia/config.toml"
      '';
    };

    security.sudo.extraRules = [
      {
        users = builtins.attrNames config.normalUsers;
        commands = [
          {
            command = "/run/current-system/sw/bin/efibootmgr -n 0000";
            options = [ "NOPASSWD" ];
          }
        ];
      }
    ];
  };

  perSystem = { pkgs, ... }: {
    packages.noctalia = inputs.noctalia.packages.${pkgs.stdenv.hostPlatform.system}.default;

    apps.export-noctalia = {
      type = "app";
      program = pkgs.writeShellApplication {
        name = "export-noctalia";
        text = ''
          set -euo pipefail
          out="/etc/nixos/modules/features/noctalia/config.toml"
          noctalia config export > "$out"

          greeter_sync="/etc/nixos/modules/features/noctalia/sync.toml"
          sudo cp /var/lib/noctalia-greeter/sync.toml $greeter_sync

          luciole_dir="/etc/nixos/modules/features/luciole"
          if [ -d "$luciole_dir" ] && [ -f "$HOME/.config/luciole/config.toml" ]; then
            cp "$HOME/.config/luciole/config.toml" "$luciole_dir/config.toml"
            if [ -f "$HOME/.config/luciole/settings.toml" ]; then
              cp "$HOME/.config/luciole/settings.toml" "$luciole_dir/settings.toml"
            fi
          fi

          echo "Exported Noctalia config to:"
          echo "  $out"
          echo "  $greeter_sync"
          echo "Exported Luciole config to:"
          echo "  $luciole_dir/config.toml"
          echo "  $luciole_dir/settings.toml"
        '';
      };
    };
  };
}
