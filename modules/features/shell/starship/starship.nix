{ self, ... }: {
  flake.nixosModules.starship = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      starship
    ];

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".config" [
          (enforceAs 0644 ./settings.toml "starship.toml")
        ])
      ];
  };
}
