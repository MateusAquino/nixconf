{ self, ... }: {
  flake.nixosModules.yazi = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [ yazi ];

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".config/yazi" [
          (enforce 0644 ./yazi.toml)
        ])
      ];
  };
}
