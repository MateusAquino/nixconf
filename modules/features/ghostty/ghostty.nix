{ self, ... }: {
  flake.nixosModules.ghostty = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [ ghostty ];

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".config/ghostty" [
          (enforce 0644 ./config.ghostty)
        ])
      ];
  };
}
