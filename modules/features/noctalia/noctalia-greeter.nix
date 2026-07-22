{ self, inputs, ... }: {
  flake.nixosModules.noctalia-greeter =
    { config, lib, ... }:
    let
      monitors = config.display.monitors;

      layoutEntries = lib.filter (entry: entry != null) (
        lib.mapAttrsToList (
          name: monitor:
          if monitor.position == null then
            null
          else
            "${name}:${toString monitor.position.x},${toString monitor.position.y}"
        ) monitors
      );

      scaleEntries = lib.mapAttrsToList (name: monitor: "${name}:${toString monitor.scale}") monitors;

      refreshEntries = lib.mapAttrsToList (
        name: monitor: "${name}:${toString monitor.intRefresh}"
      ) monitors;

    in

    {
      imports = [
        inputs.noctalia-greeter.nixosModules.default
      ];

      services.displayManager.noctalia-greeter = {
        enable = true;

        settings = {
          appearance.hide_logo = true;
          idle.timeout = 300;

          pointer.accel_speed = -0.6;
          keyboard.numlock = true;
          keyboard.layout = config.services.xserver.xkb.layout;
          keyboard.variant = config.services.xserver.xkb.variant;

          output = {
            scales = lib.concatStringsSep "; " scaleEntries;

            refresh_rate = lib.concatStringsSep "; " refreshEntries;
          }
          // lib.optionalAttrs (layoutEntries != [ ]) {
            layout = lib.concatStringsSep "; " layoutEntries;
          };
        };
      };

      systemd.tmpfiles.rules =
        with self.tmpfiles;
        installRoot [
          (directory "/var/lib/noctalia-greeter" [
            (seed 0644 ./sync.toml)
            (seedAs 0644 "${self}/assets/user/wallpapers/dark.png" "wallpaper.png")
          ])
        ];
    };
}
