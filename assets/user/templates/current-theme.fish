#!/usr/bin/env fish

function print_colors -a name foreground background
  gum format -t template "Color '$name': {{ Color \"$background}\" \"Aa\" }}{{Color \"$foreground\" \"$background\" \"Aa\" }}{{ \"\n\" }}"
end

function print_color -a name foreground
  gum format -t template "Color '$name': {{ Color \"$foreground}\" \"Bb\" }}/{{Color \"$foreground\" \"$foreground\" \"Bb\" }}{{ \"\n\" }}"
end

echo "Noctalia's colors tokens:"
echo
print_colors "primary" "{{ colors.on_primary.default.hex }}" "{{ colors.primary.default.hex }}"
print_colors "primary_container" "{{ colors.on_primary_container.default.hex }}" "{{ colors.primary_container.default.hex }}"
print_colors "primary_fixed" "{{ colors.on_primary_fixed.default.hex }}" "{{ colors.primary_fixed.default.hex }}"
print_colors "primary_fixed_dim/primary_fixed_variant" "{{ colors.on_primary_fixed_variant.default.hex }}" "{{ colors.primary_fixed_dim.default.hex }}"
echo
print_colors "secondary" "{{ colors.on_secondary.default.hex }}" "{{ colors.secondary.default.hex }}"
print_colors "secondary_container" "{{ colors.on_secondary_container.default.hex }}" "{{ colors.secondary_container.default.hex }}"
print_colors "secondary_fixed" "{{ colors.on_secondary_fixed.default.hex }}" "{{ colors.secondary_fixed.default.hex }}"
print_colors "secondary_fixed_dim/secondary_fixed_variant" "{{ colors.on_secondary_fixed_variant.default.hex }}" "{{ colors.secondary_fixed_dim.default.hex }}"
echo
print_colors "tertiary" "{{ colors.on_tertiary.default.hex }}" "{{ colors.tertiary.default.hex }}"
print_colors "tertiary_container" "{{ colors.on_tertiary_container.default.hex }}" "{{ colors.tertiary_container.default.hex }}"
print_colors "tertiary_fixed" "{{ colors.on_tertiary_fixed.default.hex }}" "{{ colors.tertiary_fixed.default.hex }}"
print_colors "tertiary_fixed_dim/tertiary_fixed_variant" "{{ colors.on_tertiary_fixed_variant.default.hex }}" "{{ colors.tertiary_fixed_dim.default.hex }}"
echo
print_colors "error" "{{ colors.on_error.default.hex }}" "{{ colors.error.default.hex }}"
print_colors "error_container" "{{ colors.on_error_container.default.hex }}" "{{ colors.error_container.default.hex }}"
echo
print_colors "surface" "{{ colors.on_surface.default.hex }}" "{{ colors.surface.default.hex }}"
print_colors "surface_variant" "{{ colors.on_surface_variant.default.hex }}" "{{ colors.surface_variant.default.hex }}"
print_colors "surface_dim" "{{ colors.surface_dim.default.hex }}" "{{ colors.surface_dim.default.hex }}"
print_colors "surface_bright" "{{ colors.surface_bright.default.hex }}" "{{ colors.surface_bright.default.hex }}"
print_colors "surface_container_lowest" "{{ colors.surface_container_lowest.default.hex }}" "{{ colors.surface_container_lowest.default.hex }}"
print_colors "surface_container_low" "{{ colors.surface_container_low.default.hex }}" "{{ colors.surface_container_low.default.hex }}"
print_colors "surface_container" "{{ colors.surface_container.default.hex }}" "{{ colors.surface_container.default.hex }}"
print_colors "surface_container_high" "{{ colors.surface_container_high.default.hex }}" "{{ colors.surface_container_high.default.hex }}"
print_colors "surface_container_highest" "{{ colors.surface_container_highest.default.hex }}" "{{ colors.surface_container_highest.default.hex }}"
echo
print_colors "background" "{{ colors.on_background.default.hex }}" "{{ colors.background.default.hex }}"
echo
print_color "outline" "{{ colors.outline.default.hex }}"
print_color "outline_variant" "{{ colors.outline_variant.default.hex }}"
print_color "shadow" "{{ colors.shadow.default.hex }}"
print_color "scrim" "{{ colors.scrim.default.hex }}"
echo
print_color "inverse_surface" "{{ colors.inverse_surface.default.hex }}"
print_color "inverse_on_surface" "{{ colors.inverse_on_surface.default.hex }}"
print_color "inverse_primary" "{{ colors.inverse_primary.default.hex }}"

echo
echo
echo "Noctalia's terminal tokens:"
echo

print_color "terminal_foreground" "{{ colors.terminal_foreground.default.hex }}"
print_color "terminal_background" "{{ colors.terminal_background.default.hex }}"
print_color "terminal_cursor" "{{ colors.terminal_cursor.default.hex }}"
print_color "terminal_cursor_text" "{{ colors.terminal_cursor_text.default.hex }}"
print_color "terminal_selection_fg" "{{ colors.terminal_selection_fg.default.hex }}"
print_color "terminal_selection_bg" "{{ colors.terminal_selection_bg.default.hex }}"
echo
print_color "terminal_normal_black" "{{ colors.terminal_normal_black.default.hex }}"
print_color "terminal_normal_red" "{{ colors.terminal_normal_red.default.hex }}"
print_color "terminal_normal_green" "{{ colors.terminal_normal_green.default.hex }}"
print_color "terminal_normal_yellow" "{{ colors.terminal_normal_yellow.default.hex }}"
print_color "terminal_normal_blue" "{{ colors.terminal_normal_blue.default.hex }}"
print_color "terminal_normal_magenta" "{{ colors.terminal_normal_magenta.default.hex }}"
print_color "terminal_normal_cyan" "{{ colors.terminal_normal_cyan.default.hex }}"
print_color "terminal_normal_white" "{{ colors.terminal_normal_white.default.hex }}"
echo
print_color "terminal_bright_black" "{{ colors.terminal_bright_black.default.hex }}"
print_color "terminal_bright_red" "{{ colors.terminal_bright_red.default.hex }}"
print_color "terminal_bright_green" "{{ colors.terminal_bright_green.default.hex }}"
print_color "terminal_bright_yellow" "{{ colors.terminal_bright_yellow.default.hex }}"
print_color "terminal_bright_blue" "{{ colors.terminal_bright_blue.default.hex }}"
print_color "terminal_bright_magenta" "{{ colors.terminal_bright_magenta.default.hex }}"
print_color "terminal_bright_cyan" "{{ colors.terminal_bright_cyan.default.hex }}"
print_color "terminal_bright_white" "{{ colors.terminal_bright_white.default.hex }}"
