{ ... }:
{
  flake.nixosModules.fish = { pkgs, ... }: {
    programs.fish = {
      enable = true;
      shellAliases = {
        q = "exit";
        c = "clear";
        cwd = "pwd";
        ducks = "du -cks * | sort -rn | head";
        gitrmb = "git branch | cut -c 3- | gum choose --no-limit | xargs git branch -D";
        ls = "eza --icons --group-directories-first -1 -al --no-time --no-filesize";
        cat = "bat";
        lsblk = "lsblk | bat -pl conf";
        lsmnt = "duf";
        lss = "dust";
        man = "batman";
        grep = "rg";
        nano = "micro";
        copy = "fish_clipboard_copy";
      };
      shellAbbrs = {
        gitam = "git commit --am";
        agit = "git add . && git";
        agitc = "git add . && git commit -m";
        agitam = "git add . && git commit --am";
      };
      interactiveShellInit = ''
        command -v direnv &> /dev/null && direnv hook fish | source
        command -v zoxide &> /dev/null && zoxide init fish --cmd cd | source

        function s
          git fetch origin --prune
          git switch $argv
          git pull origin $argv
        end

        function d-db
          docker run -d --network=host --name db -e POSTGRES_PASSWORD=postgres postgres:18-alpine
        end

        function fish_greeting
          fastfetch
        end

        function theme
          fish ~/.config/noctalia/generated/current-theme.fish
        end

        function batman
          command man $argv | bat -pl man
        end

        function md
          command cat $argv | gum format | less
        end

        function tree -a length
          set path $argv[2..-1]
          
          if test (count $path) -eq 0
            echo "Usage: tree <length> <path>"
            return 1
          end

          ls --tree -L=$length $path
        end

        function bkp --description "Append .bak to a file"
            for file in $argv
                if test -e $file
                    mv $file "$file.bak"
                    echo "$file -> $file.bak"
                else
                    echo "Error: '$file' not found" >&2
                end
            end
        end

        function unbkp --description "Remove .bak from a file"
            for file in $argv
                if string match -q "*.bak" $file
                    set -l orig (string replace -r '\.bak$' "" $file)
                    if test -e $file
                        mv $file $orig
                        echo "$file -> $orig"
                    else
                        echo "Error: '$file' not found" >&2
                    end
                else
                    echo "Error: '$file' does not end with .bak" >&2
                end
            end
        end

        eval (starship init fish)
      '';
    };

    users.defaultUserShell = pkgs.fish;
  };
}
