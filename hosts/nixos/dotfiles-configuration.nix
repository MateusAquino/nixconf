{
  config = {
    dotfiles = {
      ai.allow-local = false;
    };
    gitSetup = {
      user = {
        name = "Mateus Aquino";
        email = "mateusaqb@gmail.com";
      };
    };
    nvidiaSetup = true;
    display = {
      primary = "DP-1";

      monitors = {
        DP-1 = {
          width = 2560;
          height = 1440;

          intRefresh = 165;
          floatRefresh = 164.999;

          scale = 1.0;

          position = {
            x = 1920;
            y = 0;
          };
        };

        HDMI-A-1 = {
          width = 1920;
          height = 1080;

          intRefresh = 60;
          floatRefresh = 60.000;

          scale = 1.0;

          position = {
            x = 0;
            y = 1400;
          };
        };
      };
    };
  };
}
