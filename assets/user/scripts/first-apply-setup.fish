#!/usr/bin/env fish

if test -f $HOME/.local/state/noctalia/.first-apply
    exit 0
end

noctalia msg wallpaper-next && refresh-vscode $NOCTALIA_THEME_MODE
touch "$HOME/.local/state/noctalia/.first-apply"
