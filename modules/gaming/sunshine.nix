{ ... }: {
  flake.nixosModules.sunshine =
    { config, ... }:
    {
      services.sunshine = {
        # enable = true;
        autoStart = true;
        # capSysAdmin = true;
        openFirewall = true;
        settings = {
          capture = "wlr";
        };
      };

      hardware.uinput.enable = true;

      users.groups.uinput.members = config.normalUserNames;
    };
}
