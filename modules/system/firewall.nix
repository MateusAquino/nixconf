{ ... }: {
  flake.nixosModules.firewall = { pkgs, ... }: {
    environment.systemPackages = with pkgs; [ miniupnpc ];

    networking.firewall = {
      enable = true;
      checkReversePath = false;

      allowedTCPPorts = [
        80
        8080
        443 # vpn
        3000 # dev
        4000 # dev
        5173 # dev
        5500 # five server
        25565 # minecraft
        47984 # sunshine
        47989 # sunshine
        48010 # sunshine
        11471 # harbor
      ];

      allowedUDPPorts = [
        1194 # vpn
        47998 # sunshine
        47999 # sunshine
        48000 # sunshine
        48002 # sunshine
        48010 # sunshine
      ];

      # upnp
      extraCommands = ''
        iptables -A nixos-fw -p udp --source 192.168.1.1 --sport 1900 -j nixos-fw-accept
      '';
    };
  };
}
