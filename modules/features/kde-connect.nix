{ ... }: {
  flake.nixosModules.kde-connect = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      sshfs
    ];

    programs.kdeconnect.enable = true;

    systemd.user.services.kdeconnectd = {
      description = "KDE Connect background daemon";
      after = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      wantedBy = [ "graphical-session.target" ];

      serviceConfig = {
        ExecStart = "${pkgs.kdePackages.kdeconnect-kde}/bin/kdeconnectd";
        Restart = "on-failure";
        RestartSec = 5;
      };
    };
  };
}
