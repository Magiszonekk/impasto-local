#!/usr/bin/env bash
# Applies the local changes on top of a clean impasto clone (~/impasto, remote = the author).
# Idempotent. Usage: ./apply.sh [--no-packages | --scripts-only]
#   bin/           -> ~/.local/bin (including the browser MCP server)
#   systemd/       -> ~/.config/systemd/user (+ enables the timers and browser MCP)
#   browser-mcp-requirements.txt -> dependencies for ~/browser-agent
#   hypr-custom/*.lua   -> ~/.config/hypr/custom/   (the author never touches this directory)
#   home/zshrc.local    -> ~/.zshrc.local
#   packages/*.txt      -> installed on top of the author's list
#   patches/quickshell/ -> ~/.config/quickshell (the author has no hook here)
# --scripts-only: just the first item (bootstrap calls it before impasto is installed).
# Variables for testing on a copy: QS_DIR, HYPR_DIR, BIN_DIR, SYSTEMD_DIR, SW_DEST, ZSHRC_LOCAL.
set -euo pipefail
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
QS=${QS_DIR:-$HOME/.config/quickshell}
HYPR=${HYPR_DIR:-$HOME/.config/hypr}
BIN=${BIN_DIR:-$HOME/.local/bin}
UNITS=${SYSTEMD_DIR:-$HOME/.config/systemd/user}
MODE=${1:-}
case $MODE in ""|--no-packages|--scripts-only) ;; *) echo "usage: $0 [--no-packages|--scripts-only]" >&2; exit 2 ;; esac
b=$'\e[1m'; y=$'\e[33m'; o=$'\e[0m'
step() { printf '\n%s==> %s%s\n' "$b" "$*" "$o"; }
warn() { printf '%s%s%s\n' "$y" "$*" "$o"; }

step "User scripts and timers"
mkdir -p "$BIN" "$UNITS"
for f in "$HERE"/bin/*; do
    n=$(basename "$f")
    case $n in
        limine-dualboot) ;;                                   # bootstrap calls it via sudo; it does not go on PATH
        sw.sh) install -m 755 "$f" "${SW_DEST:-$HOME/sw.sh}"; echo "ok  ~/sw.sh" ;;
        *)     install -m 755 "$f" "$BIN/$n";      echo "ok  $n" ;;
    esac
done
install -m 644 "$HERE"/systemd/*.service "$HERE"/systemd/*.timer "$UNITS/"
if [[ -z ${SYSTEMD_DIR:-} ]]; then
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user enable sys-update-reminder.timer tools-autoupdate.timer browser-mcp.service 2>/dev/null \
        || warn "timers/browser MCP: enable after logging in to a session: systemctl --user enable --now sys-update-reminder.timer tools-autoupdate.timer browser-mcp.service"
fi

[[ $MODE == --scripts-only ]] && exit 0

step "Browser MCP: Python dependencies"
if [[ -x "$HOME/browser-agent/bin/python" ]]; then
    "$HOME/browser-agent/bin/python" -m pip install --requirement "$HERE/browser-mcp-requirements.txt"
    echo "ok  browser MCP dependencies"
    "$HOME/browser-agent/bin/python" -m camoufox fetch >/dev/null 2>&1 \
        && echo "ok  camoufox browser binary" \
        || warn "camoufox fetch failed; run: ~/browser-agent/bin/python -m camoufox fetch"
else
    warn "~/browser-agent/bin/python is missing; create the venv first (python -m venv ~/browser-agent), then run apply.sh again"
fi

step "Browser MCP: user service"
if [[ -z ${SYSTEMD_DIR:-} ]]; then
    systemctl --user daemon-reload 2>/dev/null || true
    systemctl --user enable --now browser-mcp.service 2>/dev/null \
        || warn "browser MCP: start after logging in: systemctl --user enable --now browser-mcp.service"
fi

step "Desktop entries"
mkdir -p "$HOME/.local/share/applications"
install -m 644 "$HERE/applications/impasto-speedtest.desktop" "$HOME/.local/share/applications/"; echo "ok  impasto-speedtest.desktop"

step "Hyprland: custom/"
mkdir -p "$HYPR/custom"
for f in "$HERE"/hypr-custom/*.lua; do
    install -m 644 "$f" "$HYPR/custom/$(basename "$f")"; echo "ok  $(basename "$f")"
done

step "zsh: ~/.zshrc.local"
install -m 644 "$HERE/home/zshrc.local" "${ZSHRC_LOCAL:-$HOME/.zshrc.local}"; echo "ok  .zshrc.local"

step "yazi: show hidden files"
YZ=${YAZI_TOML:-$HOME/.config/yazi/yazi.toml}
if [[ -f $YZ ]] && ! grep -q 'impasto-local: begin' "$YZ"; then
    printf '\n' >> "$YZ"; cat "$HERE/config/yazi-local.toml" >> "$YZ"; echo "ok  yazi show_hidden"
else echo "already  yazi (or no yazi.toml)"; fi

step "qutebrowser: config.py (adblock)"
QB=${QUTE_CONFIG:-$HOME/.config/qutebrowser/config.py}
mkdir -p "$(dirname "$QB")"; install -m 644 "$HERE/config/qutebrowser-config.py" "$QB"; echo "ok  qutebrowser config.py"

if [[ $MODE != --no-packages ]]; then
    step "Packages"
    mapfile -t pac < <(sed 's/#.*//' "$HERE/packages/pacman.txt" | awk 'NF{print $1}')
    mapfile -t aur < <(sed 's/#.*//' "$HERE/packages/aur.txt" | awk 'NF{print $1}')
    (( ${#pac[@]} )) && sudo pacman -S --needed --noconfirm "${pac[@]}"
    if (( ${#aur[@]} )); then
        if command -v yay >/dev/null; then yay -S --needed --noconfirm "${aur[@]}"
        else warn "yay is missing, skipping the AUR: ${aur[*]}"; fi
    fi
fi

step "Quickshell: patches"
rc=0
for p in "$HERE"/patches/quickshell/*.patch; do
    n=$(basename "$p")
    if patch -p4 -R --dry-run -s -d "$QS" < "$p" >/dev/null 2>&1; then
        echo "already  $n"
    elif patch -p4 --dry-run -s -d "$QS" < "$p" >/dev/null 2>&1; then
        patch -p4 -s -d "$QS" < "$p"; echo "applied  $n"
    else
        warn "DOES NOT APPLY $n (the author changed this part; fix the patch)"; rc=1
    fi
done

if [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} && -z ${HYPR_DIR:-} ]]; then
    hyprctl reload >/dev/null 2>&1 || true
    sleep 1; err=$(hyprctl configerrors 2>/dev/null | tr -d '\n ')
    if [[ -z $err ]]; then echo "hyprctl: config has no errors"; else warn "hyprctl configerrors: $err"; rc=1; fi
fi
exit $rc
