{ self, ... }:
{
  flake.nixosModules.micro = { config, pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      micro-full
    ];

    systemd.tmpfiles.rules =
      with self.tmpfiles;
      install config.normalUsers [
        (directory ".config/micro" [
          (enforce 0644 ./settings.json)
        ])
      ];
  };
}
