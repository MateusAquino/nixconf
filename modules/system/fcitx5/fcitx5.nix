{ self, ... }: {
  flake.nixosModules.inputMethod = { config, pkgs, ... }: {
    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".config/fcitx5" [
          (enforceAs 0644 ./config.ini "config")
          (enforceAs 0644 ./profile.ini "profile")
        ])
      ];

    i18n.inputMethod = {
      enable = true;
      type = "fcitx5";
      fcitx5 = {
        addons = with pkgs; [ fcitx5-gtk ];
        waylandFrontend = true;
        settings.addons.wayland.globalSection = {
          "Allow Overriding System XKB Settings" = "False";
        };
        settings.addons.clipboard.globalSection.Enabled = "False";
      };
    };
  };
}
