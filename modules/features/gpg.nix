{ ... }: {
  flake.nixosModules.gpg =
    { pkgs, ... }:
    {
      programs.gnupg = {
        package = pkgs.gnupg;
        agent = {
          enable = true;
          settings = {
            default-cache-ttl = 600;
            max-cache-ttl = 7200;
          };
        };
        dirmngr.enable = true;
      };

      # The NixOS gnupg module sets GPG_TTY for POSIX shells. Fish needs its
      # own hook, and gpg-agent must learn the current terminal for pinentry.
      programs.fish.interactiveShellInit = ''
        if test -t 0
          set -gx GPG_TTY (tty)
          if type -q gpg-connect-agent
            gpg-connect-agent updatestartuptty /bye >/dev/null 2>&1
          end
        end
      '';
    };
}
