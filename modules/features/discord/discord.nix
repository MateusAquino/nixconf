{ self, ... }: {
  flake.nixosModules.discord =
    { config, pkgs, ... }:
    {
      environment.systemPackages = with pkgs; [
        (discord.override {
          withOpenASAR = true;
          withVencord = true;
        })
      ];

      systemd.tmpfiles.rules =
        with self.tmpfiles;
        install config.normalUsers [
          (directory ".config/discord" [
            (seed 0644 ./settings.json)
          ])

          (directory ".config/Vencord/settings" [
            (seedAs 0644 ./vencord.json "settings.json")
          ])
        ];
    };
}
