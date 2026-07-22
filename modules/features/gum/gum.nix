{ self, ... }: {
  flake.nixosModules.gum = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [ gum ];

    nixpkgs.overlays = [
      (self: super: {
        gum = pkgs.writeShellScriptBin "gum" ''
          [ -f "$HOME/.config/noctalia/templates/gum/apply-theme.sh" ] &&
            . "$HOME/.config/noctalia/templates/gum/apply-theme.sh"
          exec ${super.gum}/bin/gum "$@"
        '';
      })
    ];

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".config/noctalia/templates/gum" [
          (enforce 0644 "${self}/assets/user/templates/gum/format.json")
          (enforce 0755 "${self}/assets/user/templates/gum/apply-theme.sh")
        ])
      ];
  };
}
