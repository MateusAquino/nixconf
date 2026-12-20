#!/usr/bin/env fish
set NOCTALIA_THEME_MODE $argv[1]

for settings_file in \
    "$HOME/.config/Code/User/settings.json" \
    "$HOME/.config/Antigravity IDE/User/settings.json"
  if not test -f "$settings_file"
    continue
  end

  if test $NOCTALIA_THEME_MODE = "dark"
    sed -i 's/iconTheme": "catppuccin-latte/iconTheme": "catppuccin-mocha/g' "$settings_file"
  else if test $NOCTALIA_THEME_MODE = "light"
    sed -i 's/iconTheme": "catppuccin-mocha/iconTheme": "catppuccin-latte/g' "$settings_file"
  end
end
