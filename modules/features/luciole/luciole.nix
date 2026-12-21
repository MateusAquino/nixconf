{ self, ... }: {
  flake.nixosModules.luciole = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      luciole
      papers
    ];

    # Needed by Luciole for Trash and remote locations (SFTP/SMB/WebDAV).
    services.gvfs.enable = true;

    # Register Luciole as the Open/Save dialog backend while keeping GTK as fallback.
    xdg.portal = {
      extraPortals = [ pkgs.luciole ];
      config.common."org.freedesktop.impl.portal.FileChooser" = [
        "luciole"
        "gtk"
      ];
    };

    # Make Luciole the default file manager and archive handler.
    xdg.mime.defaultApplications = {
      "inode/directory" = "dev.noctalia.luciole.desktop";
      "application/zip" = "dev.noctalia.luciole.desktop";
      "application/x-tar" = "dev.noctalia.luciole.desktop";
      "application/x-7z-compressed" = "dev.noctalia.luciole.desktop";
      "application/vnd.rar" = "dev.noctalia.luciole.desktop";
      "application/x-rar" = "dev.noctalia.luciole.desktop";
      "application/x-rar-compressed" = "dev.noctalia.luciole.desktop";
      "application/x-compressed-tar" = "dev.noctalia.luciole.desktop";
      "application/x-bzip2-compressed-tar" = "dev.noctalia.luciole.desktop";
      "application/x-bzip-compressed-tar" = "dev.noctalia.luciole.desktop";
      "application/x-xz-compressed-tar" = "dev.noctalia.luciole.desktop";
      "application/x-zstd-compressed-tar" = "dev.noctalia.luciole.desktop";
      "application/gzip" = "dev.noctalia.luciole.desktop";
      "application/x-bzip2" = "dev.noctalia.luciole.desktop";
      "application/x-xz" = "dev.noctalia.luciole.desktop";
      "application/zstd" = "dev.noctalia.luciole.desktop";
    };

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".config/luciole" [
          (seed 0644 ./config.toml)
          (seed 0600 ./settings.toml)
        ])
      ];
  };

  perSystem = { pkgs, ... }: {
    apps.export-luciole = {
      type = "app";
      program = pkgs.writeShellApplication {
        name = "export-luciole";
        text = ''
          set -euo pipefail
          dir="/etc/nixos/modules/features/luciole"
          cp "$HOME/.config/luciole/config.toml" "$dir/config.toml"
          if [ -f "$HOME/.config/luciole/settings.toml" ]; then
            cp "$HOME/.config/luciole/settings.toml" "$dir/settings.toml"
          fi

          echo "Exported Luciole config to:"
          echo "  $dir/config.toml"
          echo "  $dir/settings.toml"
        '';
      };
    };
  };
}
