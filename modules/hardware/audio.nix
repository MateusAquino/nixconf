{ ... }: {
  flake.nixosModules.audio = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [
      pulseaudio
      pavucontrol
    ];

    services.pulseaudio.enable = false;
    services.playerctld.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      alsa.support32Bit = true;
      pulse.enable = true;
      # jack.enable = true; test without it
    };

    security.rtkit.enable = true;
  };
}
