{ self, ... }: {
  flake.nixosModules.modrinth = { config, ... }: {
    services.tailscale.enable = true;

    services.flatpak = {
      packages = [ "flathub:app/com.modrinth.ModrinthApp//stable" ];
      overrides."com.modrinth.ModrinthApp".Context.sockets = [ "x11" ];
    };

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".local/share/applications" [
          (enforce 0644 "${self}/assets/user/apps/com.modrinth.ModrinthApp.desktop")
        ])
      ];
  };
}
