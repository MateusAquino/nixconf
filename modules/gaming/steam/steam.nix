{ self, inputs, ... }: {
  flake.nixosModules.steam = { config, pkgs, ... }: {
    nixpkgs.overlays = [
      inputs.millennium.overlays.default
    ];

    hardware.steam-hardware.enable = true;

    programs = {
      gamemode.enable = true;
      steam = {
        enable = true;
        extest.enable = true;
        package = pkgs.millennium-steam;
      };
    };

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".config/noctalia/templates/steam" [
          (enforce 0644 "${self}/assets/user/templates/steam/matugen.css")
        ])

        (directory ".config/millennium" [
          (seedAs 0644 ./millennium.json "config.json")
        ])

        (directory ".local/share/Steam/millennium" [
          (link ./themes)
        ])
      ];
  };
}
