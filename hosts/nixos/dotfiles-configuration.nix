{ pkgs, ... }:
{
  config = {
    dotfiles = {
      secretspec = {
        features = [
          "bws"
          "cli"
        ];
        extraPackages = with pkgs; [
          bws
        ];
      };

      ai.allow-local = true;
      features = {
        "ai" = {
          "llama-cpp".enable = false;
          "models".enable = false;
        };
        "kde-connect".enable = false;
      };
    };

    gitSetup = {
      user = {
        name = "MateusAquino";
        email = "mateusaqb@gmail.com";
      };
      signing = {
        enable = true;
        key = "FAA28E85E571D2FA65503C8153410600CA134953";
      };
    };

    nvidiaSetup = true;
    display = {
      primary = "DP-1";
      isVM = false;
      monitors = {
        "DP-1" = {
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
        "HDMI-A-1" = {
          width = 1920;
          height = 1080;
          intRefresh = 60;
          floatRefresh = 60.0;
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
