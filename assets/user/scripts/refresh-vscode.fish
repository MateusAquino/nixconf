#!/usr/bin/env fish
set NOCTALIA_THEME_MODE $argv[1]

if test $NOCTALIA_THEME_MODE = "dark"
  sed -i 's/iconTheme": "catppuccin-latte/iconTheme": "catppuccin-mocha/g' ~/.config/Code/User/settings.json
else if test $NOCTALIA_THEME_MODE = "light"
  sed -i 's/iconTheme": "catppuccin-mocha/iconTheme": "catppuccin-latte/g' ~/.config/Code/User/settings.json
end
