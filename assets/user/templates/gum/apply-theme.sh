# Primary:	primary, on_primary, primary_container, on_primary_container, primary_fixed, primary_fixed_dim, on_primary_fixed, on_primary_fixed_variant
# Secondary:	secondary, on_secondary, secondary_container, on_secondary_container, secondary_fixed, secondary_fixed_dim, on_secondary_fixed, on_secondary_fixed_variant
# Tertiary:	tertiary, on_tertiary, tertiary_container, on_tertiary_container, tertiary_fixed, tertiary_fixed_dim, on_tertiary_fixed, on_tertiary_fixed_variant
# Error:	error, on_error, error_container, on_error_container
# Surface:	surface, on_surface, surface_variant, on_surface_variant, surface_dim, surface_bright, surface_container_lowest, surface_container_low, surface_container, surface_container_high, surface_container_highest
# Outline: and utility	outline, outline_variant, shadow, scrim
# Inverse:	inverse_surface, inverse_on_surface, inverse_primary
# Background:	background, on_background

# gum choose
export GUM_CHOOSE_PADDING="1 1"
export GUM_CHOOSE_CURSOR_FOREGROUND="{{ colors.primary.default.hex }}"
export GUM_CHOOSE_HEADER_FOREGROUND="{{ colors.secondary.default.hex }}"
export GUM_CHOOSE_ITEM_FOREGROUND="{{ colors.surface.default.hex }}"
export GUM_CHOOSE_SELECTED_FOREGROUND="{{ colors.on_background.default.hex }}"

# gum confirm
export GUM_CONFIRM_PADDING="1 1"
export GUM_CONFIRM_PROMPT_FOREGROUND="{{ colors.secondary.default.hex }}"
export GUM_CONFIRM_PROMPT_BACKGROUND=""
export GUM_CONFIRM_SELECTED_FOREGROUND="{{ colors.on_primary.default.hex }}"
export GUM_CONFIRM_SELECTED_BACKGROUND="{{ colors.primary.default.hex }}"
export GUM_CONFIRM_UNSELECTED_FOREGROUND="{{ colors.surface_container_low.default.hex }}"
export GUM_CONFIRM_UNSELECTED_BACKGROUND="{{ colors.surface_container_high.default.hex }}"

# gum input
export GUM_INPUT_PADDING="1 1"
export GUM_INPUT_PROMPT_FOREGROUND="{{ colors.primary.default.hex }}"
export GUM_INPUT_PLACEHOLDER_FOREGROUND="{{ colors.surface_container_low.default.hex }}"
export GUM_INPUT_CURSOR_FOREGROUND="{{ colors.primary.default.hex }}"
export GUM_INPUT_HEADER_FOREGROUND="{{ colors.secondary.default.hex }}"

# gum spin
export GUM_SPIN_PADDING="1 1"
export GUM_SPIN_SPINNER_FOREGROUND="{{ colors.primary.default.hex }}"
export GUM_SPIN_TITLE_FOREGROUND="{{ colors.secondary.default.hex }}"

# gum write
export GUM_WRITE_PADDING="1 1"
export GUM_WRITE_BASE_FOREGROUND="{{ colors.surface.default.hex }}"
export GUM_WRITE_CURSOR_LINE_NUMBER_FOREGROUND="{{ colors.primary.default.hex }}"
export GUM_WRITE_CURSOR_LINE_FOREGROUND="{{ colors.on_background.default.hex }}"
export GUM_WRITE_CURSOR_FOREGROUND="{{ colors.primary.default.hex }}"
export GUM_WRITE_END_OF_BUFFER_FOREGROUND="{{ colors.surface_container_low.default.hex }}"
export GUM_WRITE_LINE_NUMBER_FOREGROUND="{{ colors.surface_container_low.default.hex }}"
export GUM_WRITE_HEADER_FOREGROUND="{{ colors.secondary.default.hex }}"
export GUM_WRITE_PLACEHOLDER_FOREGROUND="{{ colors.surface_container_low.default.hex }}"
export GUM_WRITE_PROMPT_FOREGROUND="{{ colors.tertiary.default.hex }}"

# gum format
export GUM_FORMAT_THEME="$HOME/.config/noctalia/generated/gum/format.json"

