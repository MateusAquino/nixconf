#!/usr/bin/env bash
set -euo pipefail

# This script is intentionally ordinary shell. It only collects non-secret
# choices, writes host files, and invokes SecretSpec for anything sensitive.
# Secrets are read by `secretspec nixos link`, never by this script.

export LC_ALL=C

# gpg-agent needs the current terminal for pinentry. Set it here so setup and
# repair can create/test keys without the user exporting GPG_TTY manually.
if [[ -t 0 ]]; then
  GPG_TTY="$(tty)"
  export GPG_TTY
  gpg-connect-agent updatestartuptty /bye >/dev/null 2>&1 || true
fi

host=""
host_explicit=false
provider_only=false
vm_mode=false
nixos_dir=""

repo="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
cd "$repo"
nix_bin="$(command -v nix)"
# Setup builds public flake inputs. Ignore a stale/wrong access-tokens entry in
# the current nix.conf; otherwise public GitHub inputs can fail with HTTP 401.
nix_opts=(--option access-tokens "")

provider_alias="storage"
provider_configured=false
provider_inline=false
provider_uri=""
provider_credentials=()
provider_features=()
provider_packages=()
force_link=false

current_uri=""
current_credentials=()
current_inline=false

default_name=""
default_email=""
default_nvidia=false
default_ai_local=false
default_is_vm=false
if grep -qiE 'qemu|kvm|virtualbox|vmware|bochs|parallels' /sys/class/dmi/id/product_name /sys/class/dmi/id/sys_vendor 2>/dev/null; then
  default_is_vm=true
fi
default_primary=""
default_mon_names=()
default_mon_modes=()
default_mon_scales=()
default_mon_x=()
default_mon_y=()
default_secret_features=()
default_secret_packages=()
default_signing_enable=false
default_signing_key=""
config_json=""
feature_states_json='{}'
feature_paths=()

usage() {
  cat <<'EOF'
usage: nixconf-setup [options]

  --host HOST       Create or repair hosts/HOST.
  --provider-only   Only configure the SecretSpec provider.
  --nixos-dir DIR   Source of configuration.nix/hardware-configuration.nix.
                    Defaults to /etc/nixos.
  --vm              Preset a virtual-machine display and skip Umbriel detection.
  -h, --help        Show this help.

With an existing hosts/<host> entry, values are loaded from the current NixOS
configuration and used as defaults. The host file is only replaced after a diff
is shown and confirmed, and the previous file is kept as .bak.
EOF
}

die() {
  printf 'nixconf-setup: %s\n' "$*" >&2
  exit 1
}

while (($#)); do
  case "$1" in
    --host)
      (($# >= 2)) || die "--host requires a value"
      host="$2"
      host_explicit=true
      shift 2
      ;;
    --provider-only)
      provider_only=true
      shift
      ;;
    --nixos-dir)
      (($# >= 2)) || die "--nixos-dir requires a value"
      nixos_dir="$2"
      shift 2
      ;;
    --vm)
      vm_mode=true
      default_is_vm=true
      shift
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      usage >&2
      exit 2
      ;;
  esac
done

nixos_dir="${nixos_dir:-/etc/nixos}"

provider_config="/var/lib/secretspec/provider.toml"
data_dir="/var/lib/secretspec/files"
key_dir="/var/lib/secretspec/keys"

nix_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

toml_escape() {
  printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'
}

# Decryptable files (SOPS/age) must live outside /home because the refresh
# service runs with ProtectHome=true. Copy repo-relative or home paths into the
# SecretSpec state directory.
prepare_data_file() {
  local input="$1"
  local source="$input"
  local destination
  destination="$data_dir/$(basename "$input")"

  if [[ "$input" == /* ]]; then
    if [[ ! -f "$source" ]]; then
      printf "file not found: %s\n" "$source" >&2
      return 1
    fi
    if [[ "$source" == "$data_dir/"* ]]; then
      printf '%s\n' "$source"
      return
    fi
  else
    if [[ ! -f "$repo/$input" ]]; then
      printf "file not found: %s\n" "$repo/$input" >&2
      return 1
    fi
    source="$repo/$input"
  fi

  sudo install -D -m 0600 "$source" "$destination"
  printf '%s\n' "$destination"
}

# Prepare a provider key file that the refresh service can read as root.
prepare_key_file() {
  local input="$1"
  local source="$input"
  local destination
  destination="$key_dir/$(basename "$input")"

  if [[ "$input" == /* ]]; then
    if [[ ! -f "$source" ]]; then
      printf "file not found: %s\n" "$source" >&2
      return 1
    fi
    if [[ "$source" == "$key_dir/"* ]]; then
      printf '%s\n' "$source"
      return
    fi
  else
    source="$repo/$input"
    if [[ ! -f "$source" ]]; then
      printf "file not found: %s\n" "$source" >&2
      return 1
    fi
  fi

  sudo install -D -m 0400 "$source" "$destination"
  printf '%s\n' "$destination"
}

ensure_age_key() {
  local key_path="$1"
  local age_keygen
  age_keygen="$(command -v age-keygen)"
  if [[ ! -f "$key_path" ]]; then
    sudo mkdir -p "$(dirname "$key_path")"
    if ! sudo "$age_keygen" -o "$key_path" >/dev/null; then
      printf 'could not generate an age key at %s\n' "$key_path" >&2
      return 1
    fi
    sudo chmod 0600 "$key_path"
    printf 'Generated age key: %s (back it up)\n' "$key_path" >&2
  fi
  printf '%s\n' "$key_path"
}

set_secret_with_provider() {
  local uri_template="$1"
  local key_path="$2"
  local secret="$3"
  local temp_key
  temp_key="$(mktemp)"
  if ! sudo cat "$key_path" | tee "$temp_key" >/dev/null; then
    rm -f "$temp_key"
    return 1
  fi
  chmod 0600 "$temp_key"
  local uri="${uri_template//__KEY__/$temp_key}"
  printf 'Setting %s through SecretSpec...\n' "$secret" >&2
  if ! gum spin --spinner dot --title "Building SecretSpec CLI (first run can take a few minutes)..." -- \
    "$nix_bin" "${nix_opts[@]}" build "$repo#secretspec" >/dev/null; then
    printf 'warning: could not build the SecretSpec CLI; edit the encrypted file later.\n' >&2
    rm -f "$temp_key"
    return 1
  fi
  if ! "$nix_bin" "${nix_opts[@]}" run "$repo#secretspec" -- set "$secret" --provider "$uri" 1>&2; then
    printf 'warning: could not set %s automatically; edit the encrypted file later.\n' "$secret" >&2
  fi
  rm -f "$temp_key"
}

prepare_local_encrypted() {
  local kind="$1"
  local default_file="$2"
  local label="$3"
  local mode file key_actual source recipient template copied
  local age_keygen
  age_keygen="$(command -v age-keygen)"

  mode="$(
    gum choose --header "$label setup:" \
      "Generate a new age key and file (recommended)" \
      "Use an existing age key file" \
      "Use an existing encrypted file" \
      "Back" || true
  )"
  case "$mode" in
    "" | "Back")
      return 1
      ;;
    "Generate"*)
      file="$default_file"
      key_actual="$(ensure_age_key "$key_dir/age.key")" || return 1
      ;;
    "Use an existing age key file"*)
      file="$default_file"
      local key_input
      key_input="$(provider_input "Age key file: " "/var/lib/sops-nix/key.txt")" || return 1
      [[ -n "$key_input" ]] || return 1
      key_actual="$(prepare_key_file "$key_input")" || return 1
      ;;
    "Use an existing encrypted file"*)
      file="$(provider_input "Encrypted file: " "$default_file")" || return 1
      [[ -n "$file" ]] || return 1
      local key_input
      key_input="$(provider_input "Age key file: " "/var/lib/sops-nix/key.txt")" || return 1
      [[ -n "$key_input" ]] || return 1
      key_actual="$(prepare_key_file "$key_input")" || return 1
      ;;
  esac

  if [[ -z "${key_actual:-}" ]]; then
    return 1
  fi

  if [[ "$file" == /* ]]; then
    source="$file"
  else
    source="$repo/$file"
  fi

  if [[ ! -f "$source" ]]; then
    if [[ "$mode" == "Use an existing encrypted file"* ]]; then
      printf 'file not found: %s\n' "$source" >&2
      return 1
    fi
    recipient="$(sudo "$age_keygen" -y "$key_actual")" || return 1
    mkdir -p "$(dirname "$source")"
    template="$(mktemp)"
    if [[ "$kind" == "sops" ]]; then
      local project_name
      project_name="$(sed -n 's/^name = "\(.*\)"$/\1/p' "$repo/secretspec.toml" | head -n1)"
      [[ -n "$project_name" ]] || project_name="dotfiles"
      printf '"%s":\n  default:\n    GITHUB_TOKEN: ""\n' "$project_name" >"$template"
      if ! sops --encrypt --age "$recipient" --input-type yaml --output-type yaml "$template" >"$source"; then
        rm -f "$template" "$source"
        printf 'could not create %s\n' "$file" >&2
        return 1
      fi
    else
      printf 'GITHUB_TOKEN=\n' >"$template"
      if ! age --encrypt --recipient "$recipient" -o "$source" "$template"; then
        rm -f "$template" "$source"
        printf 'could not create %s\n' "$file" >&2
        return 1
      fi
    fi
    rm -f "$template"
    printf 'Created %s (encrypted).\n' "$file" >&2
  fi

  if confirm_default "Set GITHUB_TOKEN now?" true; then
    if [[ "$kind" == "sops" ]]; then
      set_secret_with_provider "sops://$source?age_key_file=__KEY__" "$key_actual" GITHUB_TOKEN || true
    else
      set_secret_with_provider "age://$source?identity=__KEY__" "$key_actual" GITHUB_TOKEN || true
    fi
  fi

  copied="$(prepare_data_file "$file")" || return 1
  if [[ "$kind" == "sops" ]]; then
    printf 'sops://%s?age_key_file=%s\n' "$copied" "$key_actual"
  else
    printf 'age://%s?identity=%s\n' "$copied" "$key_actual"
  fi
}

write_provider_config_to() {
  local destination="$1"
  local use_sudo="$2"
  local uri="$3"
  shift 3
  local -a credentials=("$@")
  local tmp
  tmp="$(mktemp)"

  {
    printf '[project]\n'
    printf 'name = "dotfiles-nixos"\n'
    printf 'revision = "1.0"\n'
    printf 'require_reason = false\n\n'

    printf '[providers.%s]\n' "$provider_alias"
    printf 'uri = "%s"\n\n' "$(toml_escape "$uri")"

    if ((${#credentials[@]})); then
      printf '[providers.%s.credentials]\n' "$provider_alias"
      local credential
      for credential in "${credentials[@]}"; do
        printf '%s = "bootstrap"\n' "$credential"
      done
      printf '\n'
    fi

    printf '[profiles]\n'
  } >"$tmp"

  if "$use_sudo"; then
    sudo install -D -m 0644 "$tmp" "$destination"
  else
    install -D -m 0600 "$tmp" "$destination"
  fi
  rm -f "$tmp"
}

read_provider_config() {
  current_uri=""
  current_credentials=()
  current_inline=false

  local source="$provider_config"
  if [[ ! -f "$source" && -f /etc/secretspec/nixos.toml ]]; then
    # Pre-0.22 TUI path; read it for defaults and migrate on write.
    source="/etc/secretspec/nixos.toml"
  fi

  [[ -f "$source" ]] || return 1
  current_uri="$(sed -n 's/^uri = "\(.*\)"$/\1/p' "$source" | head -n1)"
  [[ -n "$current_uri" ]] || return 1

  local in_credentials=false line
  while IFS= read -r line; do
    if [[ "$line" == "[providers.${provider_alias}.credentials]" ]]; then
      in_credentials=true
      continue
    fi
    if [[ "$line" == \[* ]]; then
      in_credentials=false
      continue
    fi
    if "$in_credentials" && [[ "$line" =~ ^([A-Za-z0-9_-]+)[[:space:]]*=[[:space:]]*\"(.*)\"$ ]]; then
      current_credentials+=("${BASH_REMATCH[1]}")
    fi
  done <"$source"
  return 0
}

# Load the legacy root-global provider too, so the first repair of an older
# install still starts from the BWS/OpenBao/... alias that was already used.
read_root_global_provider() {
  local global="/root/.config/secretspec/config.toml"
  local content candidate
  content="$(sudo cat "$global" 2>/dev/null)" || return 1

  while IFS= read -r candidate; do
    case "$candidate" in
      bws://* | onepassword://* | openbao://* | vault://* | sops://* | age://* | bw://* | infisical://* | doppler://*)
        current_uri="$candidate"
        break
        ;;
    esac
  done < <(
    printf '%s\n' "$content" |
      sed -n 's/^[[:space:]]*[A-Za-z0-9_-]*[[:space:]]*=[[:space:]]*"\(.*\)"[[:space:]]*$/\1/p'
  )

  [[ -n "$current_uri" ]] || return 1
  current_inline=false
  case "$current_uri" in
    bws://*) current_credentials=(access_token) ;;
    onepassword://*) current_credentials=(service_account_token) ;;
    openbao://* | vault://* | infisical://* | doppler://*) current_credentials=(token) ;;
    sops://*) current_credentials=(age_key) ;;
    age://*) current_credentials=(identity) ;;
    bw://*) current_credentials=(session) ;;
  esac
  return 0
}

# Load the current host's NixOS values so an existing setup becomes the default.
normalize_package_name() {
  case "$1" in
    1password-cli | _1password-cli)
      printf '_1password-cli\n'
      ;;
    *)
      printf '%s\n' "$1"
      ;;
  esac
}

load_host_config() {
  # shellcheck disable=SC2016
  local expression='
    config: {
      name = config.gitSetup.user.name;
      email = config.gitSetup.user.email;
      nvidia = config.nvidiaSetup;
      aiLocal = config.dotfiles.ai.allow-local;
      isVM = config.display.isVM;
      primary = config.display.primary;
      monitors = config.display.monitors;
      featureStates =
        let
          walk = prefix: node:
            [ { name = builtins.concatStringsSep "." prefix; value = node.enable; } ]
            ++ builtins.concatLists (
              map (
                name: walk (prefix ++ [ name ]) node.${name}
              ) (builtins.attrNames (builtins.removeAttrs node [ "enable" ]))
            );
        in
        builtins.listToAttrs (
          builtins.concatLists (
            map (
              name: walk [ name ] config.dotfiles.features.${name}
            ) (builtins.attrNames config.dotfiles.features)
          )
        );
      secretFeatures = config.dotfiles.secretspec.features;
      secretPackages = map (package: package.pname or package.name) config.dotfiles.secretspec.extraPackages;
      inlineProvider = config.dotfiles.secretspec.provider;
      signing = config.gitSetup.signing;
    }
  '

  local json_file
  json_file="$(mktemp)"
  if ! gum spin --spinner dot --title "Loading current host configuration (nix eval)..." -- \
    "$nix_bin" "${nix_opts[@]}" eval --json ".#nixosConfigurations.${host}.config" --apply "$expression" >"$json_file"; then
    rm -f "$json_file"
    return 1
  fi
  config_json="$(cat "$json_file")"
  rm -f "$json_file"

  default_name="$(jq -r '.name // ""' <<<"$config_json")"
  default_email="$(jq -r '.email // ""' <<<"$config_json")"
  default_nvidia="$(jq -r '.nvidia // false' <<<"$config_json")"
  default_ai_local="$(jq -r '.aiLocal // false' <<<"$config_json")"
  default_is_vm="$(jq -r '.isVM // false' <<<"$config_json")"
  default_primary="$(jq -r '.primary // ""' <<<"$config_json")"
  default_signing_enable="$(jq -r '.signing.enable // false' <<<"$config_json")"
  default_signing_key="$(jq -r '.signing.key // ""' <<<"$config_json")"

  local name width height refresh scale x y
  while IFS=$'\t' read -r name width height refresh scale x y; do
    [[ -n "$name" ]] || continue
    default_mon_names+=("$name")
    default_mon_modes+=("${width}x${height}@${refresh}")
    default_mon_scales+=("$scale")
    default_mon_x+=("$x")
    default_mon_y+=("$y")
  done < <(
    jq -r '
      .monitors | to_entries[]
      | [
          .key,
          (.value.width | tostring),
          (.value.height | tostring),
          (.value.floatRefresh | tostring),
          (.value.scale | tostring),
          ((.value.position.x // "") | tostring),
          ((.value.position.y // "") | tostring)
        ]
      | @tsv
    ' <<<"$config_json"
  )

  feature_states_json="$(jq -c '.featureStates // {}' <<<"$config_json")"
  mapfile -t default_secret_features < <(jq -r '.secretFeatures[]?' <<<"$config_json")
  while IFS= read -r package; do
    [[ -n "$package" ]] || continue
    default_secret_packages+=("$(normalize_package_name "$package")")
  done < <(jq -r '.secretPackages[]?' <<<"$config_json")

  if jq -e '.inlineProvider != null' >/dev/null 2>&1 <<<"$config_json"; then
    current_inline=true
    current_uri="$(jq -r '.inlineProvider.uri' <<<"$config_json")"
    mapfile -t current_credentials < <(
      jq -r '.inlineProvider.credentials // {} | keys[]' <<<"$config_json"
    )
  fi

  return 0
}

infer_provider_settings() {
  local uri="$1"
  provider_features=()
  provider_packages=()
  case "$uri" in
    bws://*)
      provider_features=(cli bws)
      provider_packages=(bws)
      ;;
    onepassword://*)
      provider_features=(cli)
      provider_packages=(_1password-cli)
      ;;
    openbao://*)
      provider_features=(cli openbao)
      ;;
    vault://*)
      provider_features=(cli vault)
      ;;
    sops://*)
      provider_features=(cli sops)
      provider_packages=(sops)
      ;;
    age://*)
      provider_features=(cli age)
      ;;
    bw://*)
      provider_features=(cli bw)
      provider_packages=(bitwarden-cli)
      ;;
    infisical://*)
      provider_features=(cli infisical)
      ;;
    doppler://*)
      provider_features=(cli doppler)
      ;;
    *)
      provider_features=(cli)
      ;;
  esac
}

confirm_default() {
  local prompt="$1"
  local default="$2"
  gum confirm --default="$default" "$prompt"
}

prompt_required() {
  local prompt="$1"
  local default="${2:-}"
  local value
  while :; do
    if value="$(gum input --prompt "$prompt" --value "$default")"; then
      if [[ -n "$value" ]]; then
        printf '%s\n' "$value"
        return
      fi
      printf 'A value is required.\n' >&2
    else
      printf '%s\n' "$default"
      return
    fi
  done
}

prompt_mode() {
  local default="${1:-}"
  local value
  while :; do
    if value="$(gum input --prompt "Mode (WxH@Hz): " --value "$default")"; then
      if [[ "$value" =~ ^[0-9]+x[0-9]+@[0-9]+(\.[0-9]+)?$ ]]; then
        printf '%s\n' "$value"
        return
      fi
      printf 'Use WIDTHxHEIGHT@HZ, for example 1920x1080@60.\n' >&2
    elif [[ -n "$default" ]]; then
      printf '%s\n' "$default"
      return
    fi
  done
}

prompt_scale() {
  local default="${1:-}"
  local value
  while :; do
    if value="$(gum input --prompt "Scale (for example 1.0 or 1.25): " --value "$default")"; then
      if [[ "$value" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
        printf '%s\n' "$value"
        return
      fi
      printf 'Use a number such as 1.0, 1.25, 1.5 or 2.0.\n' >&2
    elif [[ -n "$default" ]]; then
      printf '%s\n' "$default"
      return
    fi
  done
}

choose_primary() {
  local default="${1:-}"
  local choice
  choice="$(
    gum choose --header "Monitor connector. QEMU/virtio uses Virtual-1; laptops usually use eDP-1; external monitors use DP-1 or HDMI-A-1." \
      "Virtual-1 (QEMU/virtio)" \
      "DP-1 (DisplayPort)" \
      "HDMI-A-1 (HDMI)" \
      "eDP-1 (laptop panel)" \
      "Other / type manually" || true
  )"
  case "$choice" in
    "Virtual-1"*) printf 'Virtual-1\n' ;;
    "DP-1"*) printf 'DP-1\n' ;;
    "HDMI-A-1"*) printf 'HDMI-A-1\n' ;;
    "eDP-1"*) printf 'eDP-1\n' ;;
    *) prompt_required "Monitor connector name: " "$default" ;;
  esac
}

choose_mode() {
  local default="$1"
  local choice
  local -a options=()
  [[ -n "$default" ]] && options+=("$default")
  local candidate
  for candidate in "1920x1080@60" "2560x1440@60" "2560x1440@165" "1280x720@60"; do
    [[ "$candidate" == "$default" ]] || options+=("$candidate")
  done
  options+=("Other / type manually")
  choice="$(
    gum choose --header "Refresh mode. 1920x1080@60 is a safe VM default." "${options[@]}" || true
  )"
  case "$choice" in
    "" | "Other"*) prompt_mode "$default" ;;
    *) printf '%s\n' "$choice" ;;
  esac
}

choose_scale() {
  local default="$1"
  local choice
  local -a options=()
  [[ -n "$default" ]] && options+=("$default")
  local candidate
  for candidate in "1.0" "1.25" "1.5" "2.0"; do
    [[ "$candidate" == "$default" ]] || options+=("$candidate")
  done
  options+=("Other / type manually")
  choice="$(
    gum choose --header "Display scale. 1.0 is the usual default." "${options[@]}" || true
  )"
  case "$choice" in
    "" | "Other"*) prompt_scale "$default" ;;
    *) printf '%s\n' "$choice" ;;
  esac
}

provider_input() {
  local prompt="$1"
  local default="${2:-}"
  local value
  if value="$(gum input --prompt "$prompt (Esc to go back): " --value "$default")"; then
    printf '%s\n' "$value"
    return 0
  fi
  return 1
}

restore_provider_defaults() {
  provider_configured=false
  provider_inline="$current_inline"
  provider_uri="$current_uri"
  provider_credentials=("${current_credentials[@]}")
  if ((${#default_secret_features[@]})); then
    provider_features=("${default_secret_features[@]}")
    provider_packages=("${default_secret_packages[@]}")
  elif [[ -n "$current_uri" ]]; then
    infer_provider_settings "$current_uri"
  else
    provider_features=()
    provider_packages=()
  fi
}

configure_provider() {
  while true; do
    local -a choices=()
    if [[ -n "$current_uri" ]]; then
      choices+=("Keep current provider (${current_uri%%://*})")
    fi
    choices+=(
      "Bitwarden Secrets Manager (recommended)"
      "1Password"
      "OpenBao"
      "HashiCorp Vault"
      "SOPS encrypted file (sops-nix compatible)"
      "age-encrypted file"
      "Bitwarden Password Manager"
      "Infisical"
      "Doppler"
      "Other provider URI"
      "Back / skip provider"
    )

    local choice
    choice="$(gum choose --header "Secret provider for this host (Esc goes back):" "${choices[@]}" || true)"
    if [[ -z "$choice" ]]; then
      # Esc must keep the existing provider settings, not erase them.
      restore_provider_defaults
      return 0
    fi

  local uri=""
  local inline=false
  local -a credentials=()
  local -a features=()
  local -a packages=()

  case "$choice" in
    "Keep current provider"*)
      uri="$current_uri"
      credentials=("${current_credentials[@]}")
      inline="$current_inline"
      if ((${#default_secret_features[@]})); then
        features=("${default_secret_features[@]}")
        packages=("${default_secret_packages[@]}")
      else
        infer_provider_settings "$uri"
        features=("${provider_features[@]}")
        packages=("${provider_packages[@]}")
      fi
      ;;
    "Bitwarden Secrets Manager (recommended)")
      local default_project=""
      if [[ "$current_uri" == bws://* ]]; then
        default_project="${current_uri#bws://}"
      fi
      local project
      while :; do
        if ! project="$(provider_input "BWS project UUID: " "$default_project")"; then
          continue 2
        fi
        [[ -n "$project" ]] || continue 2
        if [[ "$project" =~ ^[0-9a-fA-F-]{36}$ ]]; then
          break
        fi
        printf 'BWS project UUIDs are 36 characters, for example 00000000-0000-0000-0000-000000000000.\n' >&2
      done
      uri="bws://$project"
      credentials=(access_token)
      features=(cli bws)
      packages=(bws)
      ;;
    "1Password")
      local default_vault="Production"
      if [[ "$current_uri" == onepassword://* ]]; then
        default_vault="${current_uri#onepassword://}"
      fi
      local vault
      if ! vault="$(provider_input "1Password vault: " "$default_vault")"; then
        continue
      fi
      [[ -n "$vault" ]] || continue
      uri="onepassword://$vault"
      credentials=(service_account_token)
      features=(cli)
      packages=(_1password-cli)
      ;;
    "OpenBao")
      local default_openbao="openbao://bao.example.com:8200/secret"
      [[ "$current_uri" == openbao://* ]] && default_openbao="$current_uri"
      if ! uri="$(provider_input "OpenBao URI: " "$default_openbao")"; then
        continue
      fi
      [[ -n "$uri" ]] || continue
      credentials=(token)
      features=(cli openbao)
      ;;
    "HashiCorp Vault")
      local default_vault_uri="vault://vault.example.com:8200/secret"
      [[ "$current_uri" == vault://* ]] && default_vault_uri="$current_uri"
      if ! uri="$(provider_input "Vault URI: " "$default_vault_uri")"; then
        continue
      fi
      [[ -n "$uri" ]] || continue
      credentials=(token)
      features=(cli vault)
      ;;
    "SOPS encrypted file (sops-nix compatible)")
      local local_uri
      if ! local_uri="$(prepare_local_encrypted sops "hosts/$host/secrets.enc.yaml" "SOPS")"; then
        continue
      fi
      uri="$local_uri"
      credentials=()
      features=(cli sops)
      packages=(sops)
      ;;
    "age-encrypted file")
      local local_uri
      if ! local_uri="$(prepare_local_encrypted age "hosts/$host/secrets.age" "age")"; then
        continue
      fi
      uri="$local_uri"
      credentials=()
      features=(cli age)
      ;;
    "Bitwarden Password Manager")
      local default_collection=""
      if [[ "$current_uri" == bw://* ]]; then
        default_collection="${current_uri#bw://}"
      fi
      local collection
      if ! collection="$(provider_input "Collection (optional): " "$default_collection")"; then
        continue
      fi
      if [[ -n "$collection" ]]; then
        uri="bw://$collection"
      else
        uri="bw://"
      fi
      credentials=(session)
      features=(cli bw)
      packages=(bitwarden-cli)
      ;;
    "Infisical")
      local default_infisical_host="app.infisical.com"
      local default_infisical_project=""
      if [[ "$current_uri" == infisical://* ]]; then
        local current_infisical="${current_uri#infisical://}"
        default_infisical_host="${current_infisical%%/*}"
        default_infisical_project="${current_infisical#*/}"
      fi
      local infisical_project infisical_host
      if ! infisical_project="$(provider_input "Infisical project ID: " "$default_infisical_project")"; then
        continue
      fi
      [[ -n "$infisical_project" ]] || continue
      if ! infisical_host="$(provider_input "Infisical host: " "$default_infisical_host")"; then
        continue
      fi
      [[ -n "$infisical_host" ]] || continue
      uri="infisical://$infisical_host/$infisical_project"
      credentials=(token)
      features=(cli infisical)
      ;;
    "Doppler")
      local default_doppler_project=""
      local default_doppler_config="prd"
      if [[ "$current_uri" == doppler://* ]]; then
        local current_doppler="${current_uri#doppler://}"
        default_doppler_project="${current_doppler%%/*}"
        if [[ "$current_doppler" == */* ]]; then
          default_doppler_config="${current_doppler#*/}"
        fi
      fi
      local doppler_project doppler_config
      if ! doppler_project="$(provider_input "Doppler project: " "$default_doppler_project")"; then
        continue
      fi
      [[ -n "$doppler_project" ]] || continue
      if ! doppler_config="$(provider_input "Doppler config: " "$default_doppler_config")"; then
        continue
      fi
      [[ -n "$doppler_config" ]] || continue
      uri="doppler://$doppler_project/$doppler_config"
      credentials=(token)
      features=(cli doppler)
      ;;
    "Other provider URI")
      if ! uri="$(provider_input "Provider URI: " "$current_uri")"; then
        continue
      fi
      [[ -n "$uri" ]] || continue
      local raw_credentials raw_features raw_packages
      local default_credentials
      default_credentials="$(IFS=,; printf '%s' "${current_credentials[*]}")"
      if ! raw_credentials="$(provider_input "Credential names, comma-separated (optional): " "$default_credentials")"; then
        continue
      fi
      if ! raw_features="$(provider_input "Cargo features, comma-separated: " "cli")"; then
        continue
      fi
      if ! raw_packages="$(provider_input "Nix packages for the refresh service, space-separated (optional): " "")"; then
        continue
      fi

      if [[ -n "$raw_credentials" ]]; then
        local -a provided=()
        IFS=',' read -r -a provided <<<"$raw_credentials"
        local credential
        for credential in "${provided[@]}"; do
          credential="$(printf '%s' "$credential" | tr -d '[:space:]')"
          [[ -n "$credential" ]] && credentials+=("$credential")
        done
      fi

      if [[ -n "$raw_features" ]]; then
        IFS=',' read -r -a features <<<"$raw_features"
        local index
        for index in "${!features[@]}"; do
          features[index]="$(printf '%s' "${features[index]}" | tr -d '[:space:]')"
        done
      fi

      if [[ -n "$raw_packages" ]]; then
        read -r -a packages <<<"$raw_packages"
      fi
      ;;
    "Back / skip provider")
      printf 'Leaving provider selection unchanged.\n'
      restore_provider_defaults
      return 0
      ;;
  esac

  if [[ -z "$uri" ]]; then
    printf 'Provider selection cancelled; returning to the provider menu.\n' >&2
    continue
  fi

  # An existing host that keeps its provider inline cannot switch to /etc by
  # accident; print the new inline block for the host config instead.
  if "$existing" && "$current_inline"; then
    inline=true
  fi

  if ((${#features[@]})); then
    mapfile -t features < <(printf '%s\n' "${features[@]}" | sort -u)
  fi
  if ((${#packages[@]})); then
    mapfile -t packages < <(printf '%s\n' "${packages[@]}" | sort -u)
  fi

  provider_configured=true
  provider_inline="$inline"
  provider_uri="$uri"
  provider_credentials=("${credentials[@]}")
  provider_features=("${features[@]}")
  provider_packages=("${packages[@]}")
  break
  done
}

apply_provider() {
  if ! "$provider_configured"; then
    printf 'Provider not configured; NixOS activation will fail until %s exists.\n' "$provider_config"
    return 0
  fi

  local link_source
  if "$provider_inline"; then
    link_source="$(mktemp)"
    write_provider_config_to "$link_source" false "$provider_uri" "${provider_credentials[@]}"
    printf 'Provider embedded in hosts/%s/dotfiles-configuration.nix.\n' "${host:-<host>}"
  else
    write_provider_config_to "$provider_config" true "$provider_uri" "${provider_credentials[@]}"
    printf 'Provider written to %s\n' "$provider_config"
    link_source="$provider_config"
  fi

  if ((${#provider_credentials[@]})); then
    gum style --border rounded --padding "0 1" "Preparing SecretSpec credentials" \
      "Building the CLI first; the first run can take a few minutes."
    gum spin --spinner dot --title "Building SecretSpec CLI..." -- \
      "$nix_bin" "${nix_opts[@]}" build "$repo#secretspec" >/dev/null
    local link_manifest
    link_manifest="$(mktemp)"
    {
      printf '[project]\n'
      printf 'name = "dotfiles-link"\n'
      printf 'revision = "1.0"\n'
      printf 'require_reason = false\n'
      printf 'extends = ["%s", "%s"]\n' "$(toml_escape "$repo/secretspec.toml")" "$(toml_escape "$link_source")"
      printf '\n[profiles]\n'
    } >"$link_manifest"

    local -a link_args=("${nix_opts[@]}" run "$repo#secretspec" -- --file "$link_manifest" nixos link)
    if "$force_link"; then
      link_args+=(--force)
    fi
    "$nix_bin" "${link_args[@]}"
    rm -f "$link_manifest"
  else
    printf 'No host-sealed credential needed; skipping nixos link.\n'
  fi

  [[ "$link_source" == "$provider_config" ]] || rm -f "$link_source"

  if "$provider_only"; then
    if "$provider_inline"; then
      printf '\nAdd this to hosts/%s/dotfiles-configuration.nix:\n' "${host:-<host>}"
      printf '  dotfiles.secretspec.provider = {\n'
      printf '    uri = "%s";\n' "$(nix_escape "$provider_uri")"
      if ((${#provider_credentials[@]})); then
        printf '    credentials = {\n'
        local credential
        for credential in "${provider_credentials[@]}"; do
          printf '      %s = "bootstrap";\n' "$credential"
        done
        printf '    };\n'
      fi
      printf '  };\n'
    fi
    if ((${#provider_features[@]})); then
      printf '\nHost setting for hosts/%s/dotfiles-configuration.nix:\n' "${host:-<host>}"
      printf '  dotfiles.secretspec.features = ['
      printf ' "%s"' "${provider_features[@]}"
      printf ' ];\n'
    fi
    if ((${#provider_packages[@]})); then
      printf '  dotfiles.secretspec.extraPackages = with pkgs; ['
      printf ' %s' "${provider_packages[@]}"
      printf ' ];\n'
    fi
  fi
}

host_config_exists() {
  [[ -f "hosts/$host/dotfiles-configuration.nix" ]]
}

# Keep the primary monitor first so gum starts on the current value.
order_monitors() {
  local primary="$1"
  shift
  local -a ordered=()
  local name
  [[ -n "$primary" ]] && ordered+=("$primary")
  for name in "$@"; do
    [[ "$name" == "$primary" ]] && continue
    ordered+=("$name")
  done
  printf '%s\n' "${ordered[@]}"
}

render_feature_children() {
  local parent="$1"
  local indent="$2"
  local -a segments=()
  local path rest seg
  for path in "${disabled[@]}"; do
    [[ -n "$path" ]] || continue
    if [[ -z "$parent" ]]; then
      rest="$path"
    else
      [[ "$path" == "$parent".* ]] || continue
      rest="${path#"$parent".}"
    fi
    seg="${rest%%.*}"
    [[ -n "$seg" ]] && segments+=("$seg")
  done
  ((${#segments[@]})) || return 0
  mapfile -t segments < <(printf '%s\n' "${segments[@]}" | sort -u)
  for seg in "${segments[@]}"; do
    local full="$seg"
    [[ -n "$parent" ]] && full="$parent.$seg"
    if printf '%s\n' "${disabled[@]}" | grep -Fxq "$full"; then
      printf '%s"%s".enable = false;\n' "$indent" "$(nix_escape "$seg")"
    else
      printf '%s"%s" = {\n' "$indent" "$(nix_escape "$seg")"
      render_feature_children "$full" "$indent  "
      printf '%s};\n' "$indent"
    fi
  done
}

render_host_config() {
  local output="$1"

  local monitor_block=""
  local index mode scale width height refresh int_refresh pos_x pos_y
  for index in "${!mon_names[@]}"; do
    mode="${mon_modes[$index]}"
    scale="${mon_scales[$index]}"

    if [[ ! "$mode" =~ ^([0-9]+)x([0-9]+)@([0-9]+(\.[0-9]+)?)$ ]]; then
      die "invalid mode '$mode' for ${mon_names[$index]}; expected WxH@Hz"
    fi
    width="${BASH_REMATCH[1]}"
    height="${BASH_REMATCH[2]}"
    refresh="${BASH_REMATCH[3]}"

    if [[ ! "$scale" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
      die "invalid scale '$scale' for ${mon_names[$index]}"
    fi

    case "$refresh" in
      *.*) ;;
      *) refresh="$refresh.0" ;;
    esac
    case "$scale" in
      *.*) ;;
      *) scale="$scale.0" ;;
    esac
    int_refresh="$(printf '%.0f' "$refresh")"

    monitor_block+="        \"$(nix_escape "${mon_names[$index]}")\" = {
          width = $width;
          height = $height;
          intRefresh = $int_refresh;
          floatRefresh = $refresh;
          scale = $scale;
"
    pos_x="${mon_x[$index]:-}"
    pos_y="${mon_y[$index]:-}"
    if [[ "$pos_x" =~ ^-?[0-9]+$ && "$pos_y" =~ ^-?[0-9]+$ ]]; then
      monitor_block+="          position = {
            x = $pos_x;
            y = $pos_y;
          };
"
    fi
    monitor_block+="        };
"
  done

  local secretspec_block=""
  if "$provider_configured" || "$existing"; then
    secretspec_block="      secretspec = {
"
    if ((${#provider_features[@]})); then
      secretspec_block+="        features = [
"
      for feature in "${provider_features[@]}"; do
        secretspec_block+="          \"$feature\"
"
      done
      secretspec_block+="        ];
"
    fi
    if ((${#provider_packages[@]})); then
      secretspec_block+="        extraPackages = with pkgs; [
"
      local package
      for package in "${provider_packages[@]}"; do
        secretspec_block+="          $package
"
      done
      secretspec_block+="        ];
"
    fi
    if "$provider_inline"; then
      secretspec_block+="        provider = {
"
      secretspec_block+="          uri = \"$(nix_escape "$provider_uri")\";
"
      if ((${#provider_credentials[@]})); then
        secretspec_block+="          credentials = {
"
        local credential
        for credential in "${provider_credentials[@]}"; do
          secretspec_block+="            $credential = \"bootstrap\";
"
        done
        secretspec_block+="          };
"
      fi
      secretspec_block+="        };
"
    fi
    secretspec_block+="      };

"
  fi

  {
    printf '{ pkgs, ... }:\n{\n'
    printf '  config = {\n    dotfiles = {\n'
    printf '%s' "$secretspec_block"
    printf '      ai.allow-local = %s;\n      features = {\n' "$ai_local"
    render_feature_children "" "        "
    cat <<EOF
      };
    };

    gitSetup = {
      user = {
        name = "$(nix_escape "$name")";
        email = "$(nix_escape "$email")";
      };
      signing = {
        enable = $gpg_enable;
        key = "$(nix_escape "$gpg_key")";
      };
    };

    nvidiaSetup = $nvidia;
    display = {
      primary = "$(nix_escape "$primary")";
      isVM = $is_vm;
      monitors = {
$monitor_block      };
    };
  };
}
EOF
  } >"$output"
}


# ---------------------------------------------------------------------------
# Host selection
# ---------------------------------------------------------------------------

prompt_new_host() {
  local suggestion="$1"
  local value
  while :; do
    value="$(gum input --prompt "New host name: " --placeholder "$suggestion" || true)"
    [[ -n "$value" ]] || value="$suggestion"
    if [[ ! "$value" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]]; then
      printf 'Use letters, digits, _ or -.\n' >&2
      continue
    fi
    if [[ -f "hosts/$value/dotfiles-configuration.nix" ]]; then
      printf 'hosts/%s already exists; choose another name.\n' "$value" >&2
      suggestion="$value"
      continue
    fi
    printf '%s\n' "$value"
    return
  done
}

if [[ -z "$host" ]]; then
  host="$(cat /proc/sys/kernel/hostname 2>/dev/null || hostname -s)"
  host="$(gum input --prompt "Hostname: " --value "$host" || true)"
  [[ -n "$host" ]] || host="$(cat /proc/sys/kernel/hostname 2>/dev/null || hostname -s)"
fi

while [[ ! "$host" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]]; do
  printf 'Hostnames may contain letters, digits, _ and -.\n' >&2
  host="$(gum input --prompt "Hostname: " --value "$host" || true)"
  [[ -n "$host" ]] || host="$(cat /proc/sys/kernel/hostname 2>/dev/null || hostname -s)"
done

if host_config_exists; then
  if "$host_explicit"; then
    existing=true
  elif confirm_default "Repair existing hosts/$host?" true; then
    existing=true
  else
    host="$(prompt_new_host "${host}-vm")"
    existing=false
  fi
else
  existing=false
fi

if "$existing"; then
  if ! load_host_config; then
    printf 'warning: could not evaluate the current %s configuration; starting from generic defaults\n' "$host" >&2
  fi
fi

if ! "$current_inline"; then
  read_provider_config || true
  if "$existing" && [[ -z "$current_uri" ]]; then
    read_root_global_provider || true
  fi
fi

if "$provider_only"; then
  force_link=true
  configure_provider
  apply_provider
  exit 0
fi

if [[ "$existing" == false ]]; then
  # This setup does not install NixOS. It starts from the running system's
  # /etc/nixos (or --nixos-dir) and only writes the dotfiles host files.
  base_is_installer=false
  if [[ -f "$nixos_dir/configuration.nix" ]] &&
    grep -q 'installer/cd-dvd' "$nixos_dir/configuration.nix"; then
    base_is_installer=true
  fi

  if "$base_is_installer" ||
    [[ ! -f "$nixos_dir/configuration.nix" || ! -f "$nixos_dir/hardware-configuration.nix" ]]; then
    if "$base_is_installer"; then
      prompt="The base /etc/nixos is an installer configuration. Generate a normal configuration for this host?"
    else
      prompt="No complete base NixOS configuration in $nixos_dir. Generate the missing files for this host?"
    fi
    if ! confirm_default "$prompt" true; then
      die "configuration.nix and hardware-configuration.nix are required; pass --nixos-dir"
    fi
    generated_root="$(mktemp -d)"
    if ! nixos-generate-config --root "$generated_root" >/dev/null; then
      rm -rf "$generated_root"
      die "could not generate a base NixOS configuration"
    fi
    # Keep any usable half of an installed system's configuration.
    if ! "$base_is_installer"; then
      [[ -f "$nixos_dir/configuration.nix" ]] &&
        cp "$nixos_dir/configuration.nix" "$generated_root/etc/nixos/configuration.nix"
      [[ -f "$nixos_dir/hardware-configuration.nix" ]] &&
        cp "$nixos_dir/hardware-configuration.nix" "$generated_root/etc/nixos/hardware-configuration.nix"
    fi
    nixos_dir="$generated_root/etc/nixos"
    printf 'Using base configuration from %s\n' "$nixos_dir" >&2
  fi
fi

if "$existing"; then
  gum style --border rounded --padding "1 2" \
    "Nixconf repair" \
    "" \
    "Host: $host" \
    "Existing host config loaded. You can review and edit each section before applying."
else
  gum style --border rounded --padding "1 2" \
    "Nixconf setup" \
    "" \
    "Host: $host" \
    "Fresh host configuration. You can review and edit each section before applying."
fi

gum style --border rounded --padding "0 1" \
  "What the answers do" \
  "VM: skips the limine boot splash and uses VM-friendly display defaults." \
  "NVIDIA: enables the NVIDIA driver stack." \
  "Local AI: enables llama.cpp models and OpenCode." \
  "Feature toggles: disabled features skip their configuration and overlays." \
  "Provider: chooses where credential-backed secrets are stored."

# ---------------------------------------------------------------------------
# Configuration sections
# ---------------------------------------------------------------------------

mon_names=()
mon_modes=()
mon_scales=()
mon_x=()
mon_y=()
primary=""
disabled=()
name=""
email=""
is_vm="$default_is_vm"
nvidia="$default_nvidia"
ai_local="$default_ai_local"
gpg_enable="$default_signing_enable"
gpg_key="$default_signing_key"
if ! "$existing"; then
  gpg_enable=true
fi

configure_identity() {
  local current_name="${name:-$default_name}"
  local current_email="${email:-$default_email}"
  local current_vm="${is_vm:-$default_is_vm}"
  local current_nvidia="${nvidia:-$default_nvidia}"
  local current_ai="${ai_local:-$default_ai_local}"

  name="$(prompt_required "Git name: " "$current_name")"
  email="$(prompt_required "Git email: " "$current_email")"

  if "$vm_mode"; then
    is_vm=true
  elif confirm_default "Is this a virtual machine? (skips limine and uses VM display defaults)" "$current_vm"; then
    is_vm=true
  else
    is_vm=false
  fi

  if confirm_default "Enable NVIDIA support? (NVIDIA driver stack)" "$current_nvidia"; then
    nvidia=true
  else
    nvidia=false
  fi

  if confirm_default "Enable local AI services? (llama.cpp models and OpenCode)" "$current_ai"; then
    ai_local=true
  else
    ai_local=false
  fi
}

gpg_secret_fingerprint() {
  local query="$1"
  [[ -n "$query" ]] || return 0
  gpg --batch --with-colons --list-secret-keys "$query" 2>/dev/null |
    awk -F: '/^fpr:/ { print $10; exit }' || true
}

gpg_enable_feature() {
  if ! "$gpg_enable"; then
    return
  fi
  local -a kept=()
  local path
  for path in "${disabled[@]}"; do
    [[ "$path" == "gpg" ]] || kept+=("$path")
  done
  disabled=("${kept[@]}")
}

gpg_secret_path="/run/secretspec/current/secrets/GPG_PRIVATE_KEY"

gpg_import_from_secretspec() {
  local path="$gpg_secret_path"
  if ! sudo test -f "$path"; then
    return 1
  fi
  local temp
  temp="$(mktemp)"
  chmod 600 "$temp"
  if ! sudo cat "$path" | tee "$temp" >/dev/null; then
    rm -f "$temp"
    return 1
  fi
  if ! gpg --batch --import "$temp" >/dev/null 2>&1; then
    shred -u "$temp" 2>/dev/null || rm -f "$temp"
    return 1
  fi
  shred -u "$temp" 2>/dev/null || rm -f "$temp"
  return 0
}

configure_gpg() {
  gpg_enable_feature

  if ! confirm_default "Sign Git commits with GPG?" "$gpg_enable"; then
    gpg_enable=false
    gpg_key=""
    return
  fi
  gpg_enable=true

  local fingerprint created=false
  fingerprint="$(gpg_secret_fingerprint "$email")"
  if [[ -z "$fingerprint" && -n "$gpg_key" ]]; then
    fingerprint="$(gpg_secret_fingerprint "$gpg_key")"
  fi

  if [[ -n "$fingerprint" ]]; then
    if confirm_default "Use existing GPG key $fingerprint for signing?" true; then
      gpg_key="$fingerprint"
      gpg_enable_feature
      return
    fi
  fi

  local -a sources=("Generate a new GPG key" "Skip signing")
  if sudo test -f "$gpg_secret_path"; then
    sources=("Use the GPG key from SecretSpec" "${sources[@]}")
  elif grep -q '^GPG_PRIVATE_KEY[[:space:]]*=' "$repo/secretspec.toml" 2>/dev/null; then
    printf 'GPG_PRIVATE_KEY is declared in secretspec.toml but is not materialized yet.\n' >&2
  fi

  local source
  source="$(gum choose --header "GPG key source:" "${sources[@]}" || true)"
  case "$source" in
    "Use the GPG key from SecretSpec")
      if ! gpg_import_from_secretspec; then
        printf 'Could not import GPG_PRIVATE_KEY from SecretSpec; signing will be disabled.\n' >&2
        gpg_enable=false
        gpg_key=""
        return
      fi
      fingerprint="$(gpg_secret_fingerprint "$email")"
      ;;
    "Generate a new GPG key")
      gum style --border rounded --padding "0 1" \
        "Creating a GPG key" \
        "Choose a passphrase when gpg prompts." \
        "The public key is printed for GitHub after creation."
      if ! gpg --quick-generate-key "$name <$email>" rsa4096 sign 2y; then
        printf 'Could not create a GPG key; signing will be disabled.\n' >&2
        gpg_enable=false
        gpg_key=""
        return
      fi
      created=true
      fingerprint="$(gpg_secret_fingerprint "$email")"
      ;;
    *)
      gpg_enable=false
      gpg_key=""
      return
      ;;
  esac

  if [[ -z "$fingerprint" ]]; then
    printf 'Could not find the GPG key; signing will be disabled.\n' >&2
    gpg_enable=false
    gpg_key=""
    return
  fi

  gpg_key="$fingerprint"
  gpg_enable_feature

  if "$created"; then
    printf '\nGPG key: %s\n' "$gpg_key"
    printf 'Add this public key at https://github.com/settings/gpg/new:\n\n'
    gpg --armor --export "$gpg_key" || true
    printf '\n'
  fi
}

configure_display() {
  local index

  if ((${#mon_names[@]} == 0)); then
    if "$existing" && ((${#default_mon_names[@]})); then
      mon_names=("${default_mon_names[@]}")
      mon_modes=("${default_mon_modes[@]}")
      mon_scales=("${default_mon_scales[@]}")
      mon_x=("${default_mon_x[@]}")
      mon_y=("${default_mon_y[@]}")
      primary="$default_primary"
    elif "$is_vm"; then
      primary="Virtual-1"
      mon_names=("$primary")
      mon_modes=("1920x1080@60")
      mon_scales=("1.0")
      mon_x=("")
      mon_y=("")
    elif command -v umbriel >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
      while IFS=$'\t' read -r mon_name mon_mode mon_scale mon_pos_x mon_pos_y; do
        [[ -n "$mon_name" ]] || continue
        mon_names+=("$mon_name")
        mon_modes+=("$mon_mode")
        mon_scales+=("$mon_scale")
        mon_x+=("$mon_pos_x")
        mon_y+=("$mon_pos_y")
      done < <(
        umbriel outputs --json 2>/dev/null | jq -r '
          .[]
          | select(.enabled == true)
          | . as $output
          | (
              ($output.modes | map(select(.current == true)) | first)
              // ($output.modes | map(select(.preferred == true)) | first)
              // $output.modes[0]
              // empty
            ) as $mode
          | [
              $output.name,
              "\($mode.width)x\($mode.height)@\($mode.refresh_mhz / 1000)",
              ($output.scale // 1),
              ($output.position.x // ""),
              ($output.position.y // "")
            ]
          | @tsv
        ' || true
      )
      primary="${mon_names[0]:-}"
    fi
  fi

  if ((${#mon_names[@]} == 0)); then
    primary="$(choose_primary "Virtual-1")"
    mon_names=("$primary")
    mon_modes=("$(choose_mode "1920x1080@60")")
    mon_scales=("$(choose_scale "1.0")")
    mon_x=("")
    mon_y=("")
    return
  fi

  if ! printf '%s\n' "${mon_names[@]}" | grep -Fxq "$primary"; then
    primary="${mon_names[0]}"
  fi

  local monitor_summary=""
  for index in "${!mon_names[@]}"; do
    monitor_summary+="${mon_names[$index]}: ${mon_modes[$index]}, scale ${mon_scales[$index]}"
    if [[ -n "${mon_x[$index]:-}" && -n "${mon_y[$index]:-}" ]]; then
      monitor_summary+=", position ${mon_x[$index]},${mon_y[$index]}"
    fi
    monitor_summary+=$'\n'
  done

  gum style --border rounded --padding "0 1" \
    "Current displays" \
    "$monitor_summary"

  if confirm_default "Keep these display settings?" true; then
    return
  fi

  mapfile -t ordered_monitors < <(order_monitors "$primary" "${mon_names[@]}")
  local chosen
  chosen="$(gum choose --header "Primary monitor (used for the boot splash):" "${ordered_monitors[@]}" || true)"
  [[ -n "$chosen" ]] && primary="$chosen"

  for index in "${!mon_names[@]}"; do
    mon_modes[index]="$(choose_mode "${mon_modes[index]}")"
    mon_scales[index]="$(choose_scale "${mon_scales[index]}")"
  done
}

walk_feature_dir() {
  local parent="$1"
  local dir="$2"
  local own="$3"
  local entry name base
  for entry in "$dir"/*; do
    [[ -e "$entry" ]] || continue
    name="$(basename "$entry")"
    if [[ -d "$entry" ]]; then
      if find "$entry" -type f -name '*.nix' -print -quit | grep -q .; then
        feature_paths+=("${parent:+$parent.}$name")
        walk_feature_dir "${parent:+$parent.}$name" "$entry" "$name"
      fi
    elif [[ -f "$entry" && "$name" == *.nix ]]; then
      base="${name%.nix}"
      [[ "$base" == "options" || "$base" == "default" || "$base" == "$own" ]] && continue
      feature_paths+=("${parent:+$parent.}$base")
    fi
  done
}

feature_build_relationships() {
  feature_is_group=()
  feature_parent=()
  feature_end=()
  local i j path parent
  for i in "${!feature_paths[@]}"; do
    path="${feature_paths[$i]}"
    parent="${path%.*}"
    if [[ "$parent" == "$path" ]]; then
      feature_parent[i]=-1
    else
      feature_parent[i]=-1
      for j in "${!feature_paths[@]}"; do
        if [[ "${feature_paths[$j]}" == "$parent" ]]; then
          feature_parent[i]=$j
          break
        fi
      done
    fi
    feature_is_group[i]=0
    feature_end[i]=$i
    for ((j = i + 1; j < ${#feature_paths[@]}; j++)); do
      if [[ "${feature_paths[$j]}" == "$path".* ]]; then
        feature_is_group[i]=1
        feature_end[i]=$j
      else
        break
      fi
    done
  done
}

feature_toggle() {
  local index="$1"
  local j p new any
  if ((feature_is_group[index])); then
    local all=1
    for ((j = index + 1; j <= feature_end[index]; j++)); do
      if ((feature_selected[j] == 0)); then
        all=0
        break
      fi
    done
    if ((all)); then
      new=0
    else
      new=1
    fi
    feature_selected[index]=$new
    for ((j = index + 1; j <= feature_end[index]; j++)); do
      feature_selected[j]=$new
    done
  else
    feature_selected[index]=$((1 - feature_selected[index]))
  fi

  p=${feature_parent[index]}
  while ((p >= 0)); do
    any=0
    for ((j = p + 1; j <= feature_end[p]; j++)); do
      if ((feature_selected[j] == 1)); then
        any=1
        break
      fi
    done
    feature_selected[p]=$any
    p=${feature_parent[p]}
  done
}

feature_checklist() {
  local old_stty rows visible cursor=0 start=0 key seq i j check marker all none any new
  old_stty="$(stty -g)"
  stty -echo -icanon min 1 time 0
  printf '\033[?1049h\033[?25l'
  trap 'stty "$old_stty"; printf "\033[?1049l\033[?25h"; exit 130' INT TERM

  local accept=false cancel=false
  while :; do
    rows="$(stty size 2>/dev/null | cut -d' ' -f1)"
    [[ "$rows" =~ ^[0-9]+$ ]] || rows=24
    visible=$((rows - 7))
    if ((visible < 5)); then
      visible=5
    fi
    if ((cursor < start)); then
      start=$cursor
    fi
    if ((cursor >= start + visible)); then
      start=$((cursor - visible + 1))
    fi

    printf '\033[H\033[2J'
    printf 'Features: Space toggles, Up/Down moves, a all/none, Enter applies, Esc cancels.\n'
    printf 'Groups toggle all children. [x] enabled, [ ] disabled, [-] partial.\n\n'

    for ((i = start; i < ${#feature_paths[@]} && i < start + visible; i++)); do
      marker=" "
      if ((i == cursor)); then
        marker=">"
      fi
      if ((feature_is_group[i])); then
        all=1
        none=1
        for ((j = i + 1; j <= feature_end[i]; j++)); do
          if ((feature_selected[j] == 1)); then
            none=0
          else
            all=0
          fi
        done
        if ((none)); then
          check="[ ]"
        elif ((all)); then
          check="[x]"
        else
          check="[-]"
        fi
      else
        if ((feature_selected[i] == 1)); then
          check="[x]"
        else
          check="[ ]"
        fi
      fi
      printf '%s - %s %s\n' "$marker" "$check" "${feature_paths[i]}"
    done
    printf '\n'

    IFS= read -rsn1 key || true
    case "$key" in
      " " | x)
        feature_toggle "$cursor"
        ;;
      j)
        if ((cursor < ${#feature_paths[@]} - 1)); then
          cursor=$((cursor + 1))
        fi
        ;;
      k)
        if ((cursor > 0)); then
          cursor=$((cursor - 1))
        fi
        ;;
      a)
        any=0
        for ((j = 0; j < ${#feature_paths[@]}; j++)); do
          if ((feature_selected[j] == 1)); then
            any=1
            break
          fi
        done
        new=1
        if ((any)); then
          new=0
        fi
        for ((j = 0; j < ${#feature_paths[@]}; j++)); do
          feature_selected[j]=$new
        done
        ;;
      "")
        accept=true
        break
        ;;
      $'\x1b')
        IFS= read -rsn2 -t 0.05 seq || true
        case "$seq" in
          "[A")
            if ((cursor > 0)); then
              cursor=$((cursor - 1))
            fi
            ;;
          "[B")
            if ((cursor < ${#feature_paths[@]} - 1)); then
              cursor=$((cursor + 1))
            fi
            ;;
          "")
            cancel=true
            break
            ;;
        esac
        ;;
      q | Q)
        cancel=true
        break
        ;;
    esac
  done

  stty "$old_stty"
  printf '\033[?1049l\033[?25h'
  trap - INT TERM

  if "$cancel" || ! "$accept"; then
    return 0
  fi

  disabled=()
  for i in "${!feature_paths[@]}"; do
    if ((feature_selected[i] == 0)); then
      local has_ancestor=false
      for j in "${!feature_paths[@]}"; do
        if ((feature_selected[j] == 0)) && [[ "${feature_paths[$i]}" == "${feature_paths[$j]}".* ]]; then
          has_ancestor=true
          break
        fi
      done
      if ! "$has_ancestor"; then
        disabled+=("${feature_paths[$i]}")
      fi
    fi
  done
}

configure_features() {
  feature_paths=()
  walk_feature_dir "" "$repo/modules/features" ""
  feature_paths+=("gaming")
  walk_feature_dir "gaming" "$repo/modules/gaming" "gaming"
  mapfile -t feature_paths < <(printf '%s\n' "${feature_paths[@]}" | sort -u)
  ((${#feature_paths[@]})) || return 0

  local -a feature_selected=()
  local -a feature_is_group=()
  local -a feature_parent=()
  local -a feature_end=()
  feature_build_relationships

  local -a disabled_state=()
  mapfile -t disabled_state < <(
    jq -r 'to_entries[] | select(.value == false) | .key' <<<"$feature_states_json"
  )

  local path state i j any
  for i in "${!feature_paths[@]}"; do
    path="${feature_paths[$i]}"
    state=1
    for j in "${disabled_state[@]}"; do
      if [[ "$path" == "$j" || "$path" == "$j".* ]]; then
        state=0
        break
      fi
    done
    feature_selected[i]=$state
  done

  for ((i = ${#feature_paths[@]} - 1; i >= 0; i--)); do
    if ((feature_is_group[i])); then
      any=0
      for ((j = i + 1; j <= feature_end[i]; j++)); do
        if ((feature_selected[j] == 1)); then
          any=1
          break
        fi
      done
      feature_selected[i]=$any
    fi
  done

  feature_checklist
}
show_summary() {
  local monitor_summary=""
  local index
  for index in "${!mon_names[@]}"; do
    monitor_summary+="${mon_names[$index]} ${mon_modes[$index]} @${mon_scales[$index]}"
    [[ "$index" -lt $((${#mon_names[@]} - 1)) ]] && monitor_summary+="; "
  done

  local disabled_summary="none"
  ((${#disabled[@]})) && disabled_summary="${disabled[*]}"

  local provider_storage="not configured"
  if "$provider_configured"; then
    if "$provider_inline"; then
      provider_storage="host config"
    else
      provider_storage="$provider_config"
    fi
  fi

  local signing_summary="disabled"
  if "$gpg_enable"; then
    signing_summary="enabled (${gpg_key:-key pending})"
  fi

  gum style --border rounded --padding "1 2" \
    "Host: $host" \
    "Git: $name <$email>" \
    "GPG signing: $signing_summary" \
    "VM: $is_vm | NVIDIA: $nvidia | Local AI: $ai_local" \
    "Primary: $primary" \
    "Displays: $monitor_summary" \
    "Disabled features: $disabled_summary" \
    "Provider: ${provider_uri:-not configured}" \
    "Provider storage: $provider_storage"
}

review_host_file() {
  local file="hosts/$host/dotfiles-configuration.nix"
  if ! confirm_default "Open $file for review/editing?" true; then
    return
  fi
  local editor
  editor="$(command -v micro || command -v nano || command -v vi || true)"
  if [[ -z "$editor" ]]; then
    printf 'No editor found; review %s manually.\n' "$file" >&2
    return
  fi
  "$editor" "$file" || true
}

link_etc_nixos() {
  if [[ -L /etc/nixos && "$(readlink -f /etc/nixos 2>/dev/null || true)" == "$repo" ]]; then
    return
  fi
  if ! confirm_default "Link /etc/nixos to $repo? Future rebuilds will use this checkout." true; then
    return
  fi
  if [[ -e /etc/nixos && ! -L /etc/nixos ]]; then
    local backup="/etc/nixos.before-dotfiles"
    [[ -e "$backup" ]] && backup="$backup.$(date +%s)"
    sudo mv /etc/nixos "$backup"
    printf 'Moved the previous /etc/nixos to %s\n' "$backup" >&2
  fi
  sudo ln -sfn "$repo" /etc/nixos
  printf 'Linked /etc/nixos -> %s\n' "$repo"
}

apply_and_finish() {
  applied=false
  if ! "$provider_configured" && [[ -z "$current_uri" ]]; then
    if ! confirm_default "No provider is configured; the system may fail to activate. Apply anyway?" true; then
      return 0
    fi
  fi
  local tmp_host
  tmp_host="$(mktemp)"

  if "$existing"; then
    if [[ -f "$nixos_dir/configuration.nix" ]] && confirm_default "Refresh configuration.nix from $nixos_dir?" false; then
      cp "$nixos_dir/configuration.nix" "hosts/$host/configuration.nix"
    fi
    if [[ -f "$nixos_dir/hardware-configuration.nix" ]] && confirm_default "Refresh hardware-configuration.nix from $nixos_dir?" false; then
      cp "$nixos_dir/hardware-configuration.nix" "hosts/$host/hardware-configuration.nix"
    fi
  else
    mkdir -p "hosts/$host"
    cp "$nixos_dir/configuration.nix" "hosts/$host/configuration.nix"
    cp "$nixos_dir/hardware-configuration.nix" "hosts/$host/hardware-configuration.nix"
  fi

  gpg_enable_feature
  render_host_config "$tmp_host"

  if "$existing"; then
    local current_host_file="hosts/$host/dotfiles-configuration.nix"
    if cmp -s "$tmp_host" "$current_host_file"; then
      printf 'No changes to %s\n' "$current_host_file"
      rm -f "$tmp_host"
    else
      printf '\nChanges for %s:\n\n' "$current_host_file"
      diff -u "$current_host_file" "$tmp_host" || true
      printf '\n'
      if confirm_default "Apply these changes?" true; then
        cp "$current_host_file" "$current_host_file.bak"
        mv "$tmp_host" "$current_host_file"
        printf 'Backup: %s.bak\n' "$current_host_file"
      else
        rm -f "$tmp_host"
        printf 'Kept %s; returning to the review menu.\n' "$current_host_file"
        return 0
      fi
    fi
  else
    mv "$tmp_host" "hosts/$host/dotfiles-configuration.nix"
  fi

  # Flake evaluation only sees files known to Git. Mark a new host as
  # intent-to-add so `nixos-rebuild` can see it.
  if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    git add -N "hosts/$host" 2>/dev/null || true
  fi

  apply_provider
  applied=true

  link_etc_nixos
  review_host_file

  gum style --border rounded --padding "1 2" \
    "Saved hosts/$host" \
    "" \
    "Review the generated dotfiles-configuration.nix before switching."

  if ! "$provider_configured"; then
    printf 'Next: configure a provider with nix run .#setup -- --provider-only, then:\n'
    printf '  sudo env NIX_CONFIG='"'"'access-tokens ='"'"' nixos-rebuild switch --flake .#%s\n' "$host"
  elif confirm_default "Run nixos-rebuild switch now?" false; then
    rebuild_bin="$(command -v nixos-rebuild)"
    sudo env NIX_CONFIG='access-tokens =' "$rebuild_bin" switch --flake ".#$host"
  else
    printf 'Next: sudo env NIX_CONFIG='"'"'access-tokens ='"'"' nixos-rebuild switch --flake .#%s\n' "$host"
  fi
}

# ---------------------------------------------------------------------------
# Main review loop
# ---------------------------------------------------------------------------

configure_identity
configure_display
configure_features
configure_gpg
configure_provider

while true; do
  show_summary
  action="$(
    gum choose --header "Review configuration. Enter selects; Esc quits without applying." \
      "Apply and continue" \
      "Edit identity" \
      "Edit display" \
      "Edit features" \
      "Edit GPG signing" \
      "Edit provider" \
      "Quit without applying" || true
  )"

  case "$action" in
    "Apply and continue")
      apply_and_finish
      if "$applied"; then
        exit 0
      fi
      ;;
    "Edit identity")
      configure_identity
      ;;
    "Edit display")
      configure_display
      ;;
    "Edit features")
      configure_features
      ;;
    "Edit GPG signing")
      configure_gpg
      ;;
    "Edit provider")
      configure_provider
      ;;
    "" | "Quit without applying")
      printf 'No changes applied.\n'
      exit 0
      ;;
  esac
done
