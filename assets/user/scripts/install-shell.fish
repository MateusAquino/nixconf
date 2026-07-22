#!/usr/bin/env fish

# if file already exists at /etc/nixos/scripts/install-shell.fish, then exit
if test -f /etc/nixos/assets/user/scripts/install-shell.fish
    echo "File /etc/nixos/assets/user/scripts/install-shell.fish already exists. Exiting."
    exit 1
end

set host (hostname)
echo $host
