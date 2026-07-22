#!/usr/bin/sh
set -eu

# Discover Obsidian vaults by finding .obsidian directories.
# Creates the snippets/ folder if it doesn't exist and enables the snippet
# in each vault's appearance.json.

snippet_name="noctalia"

find_vaults() {
    # Search common locations for Obsidian vaults (up to 4 levels deep)
    find "$HOME" -maxdepth 4 -name ".obsidian" -type d 2>/dev/null | sort -u
}

case "${1:-}" in
    output)
        # Called by noctalia to determine output paths.
        # Print one path per line for each discovered vault.
        find_vaults | while IFS= read -r obsidian_dir; do
            snippets_dir="$obsidian_dir/snippets"
            mkdir -p "$snippets_dir"
            printf '%s\n' "$snippets_dir/$snippet_name.css"
        done
        ;;

    apply)
        # Called after rendering. Enable the snippet in each vault's appearance.json.
        find_vaults | while IFS= read -r obsidian_dir; do
            appearance_file="$obsidian_dir/appearance.json"

            if [ ! -f "$appearance_file" ]; then
                jq -n --arg snippet "$snippet_name" \
                    '{enabledCssSnippets: [$snippet]}' \
                    > "$appearance_file"
                continue
            fi

            # Add noctalia to enabledCssSnippets if not already present.
            tmp_file="${appearance_file}.tmp"

            if jq --arg snippet "$snippet_name" \
                '(.enabledCssSnippets //= []) |
                 if (.enabledCssSnippets | index($snippet)) == null
                 then .enabledCssSnippets += [$snippet]
                 else .
                 end' \
                "$appearance_file" > "$tmp_file"
            then
                mv "$tmp_file" "$appearance_file"
            else
                rm -f "$tmp_file"
            fi
        done
        ;;

    *)
        printf 'Usage: %s {output|apply}\n' "$0" >&2
        exit 1
        ;;
esac
