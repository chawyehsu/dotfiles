#!/usr/bin/env bash
# This is the machine translated version of the PowerShell script
# for restricted environments where PowerShell may not be available.
# install.ps1 is still the primary installation script.
set -euo pipefail

#---------  Defaults  ---------#
SRCROOT="$(cd "$(dirname "$0")" && pwd)"
DSTROOT="$HOME"
BACKUP_DIR="$HOME/dotfiles.backup$(date +%Y%m%d%H%M%S)"
NO_BACKUP=false
NO_DOMESTIC=false
ASSUME_YES=false

usage() {
  cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  --backup-dir DIR   Directory to store backup files (default: ~/dotfiles.backup<timestamp>)
  --no-backup        Do not backup existing dotfiles
  --no-domestic      Use dotfiles not optimized for domestic (China) network
  --assume-yes       Skip confirmation prompt
  -h, --help         Show this help
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --backup-dir)
      if [[ $# -lt 2 || -z "$2" ]]; then
        echo "Error: --backup-dir requires a directory argument." >&2
        usage >&2
        exit 2
      fi
      BACKUP_DIR="$2"
      shift 2
      ;;
    --no-backup)   NO_BACKUP=true; shift ;;
    --no-domestic) NO_DOMESTIC=true; shift ;;
    --assume-yes)  ASSUME_YES=true; shift ;;
    -h|--help)     usage; exit 0 ;;
    *)             echo "Unknown option: $1"; usage; exit 1 ;;
  esac
done

#---------  Platform  ---------#
is_macos() { [[ "$(uname -s)" == "Darwin" ]]; }
is_linux() { [[ "$(uname -s)" == "Linux" ]]; }

if ! is_macos && ! is_linux; then
  echo "Error: unsupported platform: $(uname -s)" >&2
  exit 1
fi

#---------  Prerequisites  ---------#
if ! command -v jq &>/dev/null; then
  echo "Error: jq is required but not installed." >&2
  exit 1
fi

LINKS_FILE="$SRCROOT/links.json"
if [[ ! -f "$LINKS_FILE" ]]; then
  echo "Error: links.json not found at $LINKS_FILE" >&2
  exit 1
fi

#---------  Functions  ---------#
# Parse links.json via jq, filtering by current OS and resolving sources.
# Outputs NUL-separated fields: path, source, replacement count, then paths.
parse_links() {
  local plat
  if is_macos; then
    plat="macos"
  else
    plat="linux"
  fi

  jq -j --arg plat "$plat" --arg home "$HOME" --arg no_domestic "$NO_DOMESTIC" '
    .[]
    | select(.os == null or (.os | index($plat) != null) or (.os | index("unix") != null))
    | (.path | gsub("\\$HOME"; $home)) as $path
    | (if $no_domestic == "true" then (.source // .path)
       else (.domestic // .source // .path)
       end) as $source
    | (.replace // []) as $replace
    | "\($path)\u0000\($source)\u0000\($replace | length)\u0000",
      ($replace[] | "\(.)\u0000")
  ' "$LINKS_FILE"
}

backup_item() {
  local path="$1"
  [[ -e "$path" || -L "$path" ]] || return 0

  local rel="${path#"${DSTROOT}/"}"
  local dest="$BACKUP_DIR/$rel"
  [[ -e "$dest" || -L "$dest" ]] && rm -rf "$dest"
  mkdir -p "$(dirname "$dest")"
  if ! cp -R "$path" "$dest"; then
    echo "Error: failed to back up $path" >&2
    exit 1
  fi
  $NO_BACKUP || echo -e "\033[90mBacked up $path\033[0m"
  rm -rf "$path"
}

abs_path() {
  local base="$1" path="$2"
  [[ "$path" = /* ]] && echo "$path" || echo "$base/$path"
}

link_item() {
  local src="$1" dst="$2"
  [[ "$src" = /* ]] || src="$SRCROOT/$src"
  [[ "$dst" = /* ]] || dst="$DSTROOT/$dst"
  mkdir -p "$(dirname "$dst")"
  ln -sfn "$src" "$dst"
  echo -e "\033[32mLinked\033[0m $dst \033[90m-> $src\033[0m"
}

# Parse the link definitions before making any changes.
LINKS_RECORDS="$(mktemp "${TMPDIR:-/tmp}/dotfiles-links.XXXXXX")"
trap 'rm -f "$LINKS_RECORDS"' EXIT
parse_links > "$LINKS_RECORDS"

#---------  Main  ---------#
echo -e "\033[31mThis will overwrite all current local dotfiles\033[0m"
if $NO_BACKUP; then
  echo -e "\033[31m[CAUTION!] No backup will be created\033[0m"
else
  echo -e "\033[33mA backup will be created at $BACKUP_DIR\033[0m"
fi
if ! $ASSUME_YES; then
  read -rp "Press ENTER to continue or Ctrl+C to cancel"
fi

if [[ -e "$BACKUP_DIR" || -L "$BACKUP_DIR" ]]; then
  echo "Backup directory already exists: $BACKUP_DIR" >&2
  exit 1
fi
mkdir -p "$BACKUP_DIR"

# Process link definitions from links.json
while IFS= read -r -d '' path &&
      IFS= read -r -d '' source &&
      IFS= read -r -d '' replace_count; do
  deprecated=()
  for ((i = 0; i < replace_count; i++)); do
    if ! IFS= read -r -d '' dep; then
      echo "Error: incomplete link record in parsed links." >&2
      exit 1
    fi
    deprecated+=("$dep")
  done

  # Back up original file and deprecated paths
  backup_item "$(abs_path "$DSTROOT" "$path")"
  if (( replace_count > 0 )); then
    for dep in "${deprecated[@]}"; do
      backup_item "$(abs_path "$DSTROOT" "$dep")"
    done
  fi

  link_item "$source" "$path"
done < "$LINKS_RECORDS"

# gnupg directory permission fix
gnupg_path="$DSTROOT/.gnupg"
if [[ -d "$gnupg_path" ]]; then
  echo -e "\033[33mUpdated permissions for gnupg directory at $gnupg_path\033[0m"
  chown -R "$(whoami)" "$gnupg_path"
  find "$gnupg_path" -type d -exec chmod 700 {} +
  find "$gnupg_path" -type f -exec chmod 600 {} +
fi

# WSL detection
if is_linux && grep -qi microsoft /proc/version 2>/dev/null; then
  echo -e "\033[33mDetected WSL environment. You probably want to apply wsl config for the guest Linux by:\033[0m"
  echo -e "\033[36m  sudo cp $SRCROOT/.config/wsl/wsl.conf /etc/wsl.conf\033[0m"
fi

# Non-domestic mark
marker="$DSTROOT/.cache/.nodomestic"
if $NO_DOMESTIC; then
  mkdir -p "$DSTROOT/.cache"
  touch "$marker"
elif [[ -e "$marker" || -L "$marker" ]]; then
  rm -f "$marker"
fi

# Delete backup if NoBackup is specified
if $NO_BACKUP; then
  rm -rf "$BACKUP_DIR"
fi
