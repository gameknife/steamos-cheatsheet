#!/usr/bin/env bash
# Restore Fcitx5 Chinese input support after a SteamOS system update.
# Run this as your normal desktop user (not with `sudo bash ...`).

set -Eeuo pipefail

if (( EUID == 0 )); then
  echo "Run this script as the desktop user, without sudo." >&2
  exit 1
fi

if ! command -v steamos-readonly >/dev/null || ! command -v pacman >/dev/null; then
  echo "This recovery script is intended for SteamOS." >&2
  exit 1
fi

usage() {
  cat <<'EOF'
Usage: ./recover-chinese-input.sh [--rime]

Installs Fcitx5 and the Chinese addons.  Pass --rime to also install the
Rime engine (recommended only if you use Rime/小鹤/雾凇, etc.).
EOF
}

packages=(fcitx5 fcitx5-chinese-addons fcitx5-configtool)
case "${1:-}" in
  "") ;;
  --rime) packages+=(fcitx5-rime) ;;
  -h|--help) usage; exit 0 ;;
  *) usage >&2; exit 2 ;;
esac

sudo -v

# SteamOS mounts its OS partition read-only.  Return it to its original state
# even when package installation fails.
readonly_was_enabled=false
if [[ "$(steamos-readonly status)" == "enabled" ]]; then
  readonly_was_enabled=true
  sudo steamos-readonly disable
fi
restore_readonly() {
  if "$readonly_was_enabled"; then
    sudo steamos-readonly enable
  fi
}
trap restore_readonly EXIT

# A previous `pacman-key --init` creates an empty local key database.  Populate
# both keyrings so Pacman can verify Arch and SteamOS (Holo) package signatures.
# This is local-only and does not weaken Pacman's signature verification.
sudo pacman-key --populate archlinux holo

sudo pacman -Sy --needed --noconfirm "${packages[@]}"

# KDE/Wayland reads this at login.  It is in the home directory, so SteamOS
# updates do not remove it.  Existing Fcitx/Rime user dictionaries are kept.
mkdir -p "$HOME/.config/environment.d"
cat >"$HOME/.config/environment.d/90-fcitx5.conf" <<'EOF'
GTK_IM_MODULE=fcitx
QT_IM_MODULE=fcitx
XMODIFIERS=@im=fcitx
EOF

echo
echo "Chinese input packages have been restored. Log out and back in, then open"
echo "Fcitx 5 Configuration to add Pinyin or Rime and use Ctrl+Space to switch."
