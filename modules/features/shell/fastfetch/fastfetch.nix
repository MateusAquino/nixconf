{ self, ... }: {
  flake.nixosModules.fastfetch = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      fastfetch
    ];

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".config/fastfetch" [
          (enforce 0644 "${self}/assets/user/nixos.txt")
          (enforceAs 0644 ./config.json "config.jsonc")
        ])
      ];
  };
}
