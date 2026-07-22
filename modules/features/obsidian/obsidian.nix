{ self, ... }: {
  flake.nixosModules.obsidian = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [ obsidian ];

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".config/noctalia/templates/obsidian" [
          (enforce 0644 "${self}/assets/user/templates/obsidian/obsidian.css")
          (enforce 0755 "${self}/assets/user/templates/obsidian/apply-theme.sh")
        ])
      ];
  };
}
