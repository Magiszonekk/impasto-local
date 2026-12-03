#!/usr/bin/env bash
# Update from the impasto author + re-apply the local changes.
# setup keeps files edited in place (the new version lands beside them as .new),
# so the patched files first go back to the repo's version, then update, then the patches.
#
# Usage:
#   update.sh [args...]              full update (Settings → System → Updates calls this)
#   update.sh --after-system-update  called by sys-update after pacman/yay: pull the author
#                                    and this overlay only when they moved, rebuild the
#                                    plugins when Hyprland changed, re-apply the overlay
#                                    and restart Quickshell.
# Environment: IMPASTO_DIR (the clean clone), HYPR_CHANGED=1 (Hyprland version changed).
set -euo pipefail
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
IMPASTO=${IMPASTO_DIR:-$HOME/impasto}
[[ -d "$IMPASTO" ]] || { echo "no impasto clone at $IMPASTO" >&2; exit 1; }
cd "$IMPASTO"
git remote get-url origin | grep -q andreumassanet || { echo "the clone's origin does not point at the author" >&2; exit 1; }
[[ -z $(git status --porcelain) ]] || { echo "the impasto clone has local changes; the overlay is meant to live separately" >&2; exit 1; }

warn() { printf '\033[33m%s\033[0m\n' "$*" >&2; }

paths=$(grep -h '^+++ b/' "$HERE"/patches/quickshell/*.patch | sed 's|^+++ b/home/||' | sort -u)
restore_patched() {
  echo "==> restoring the patched files to the repo's version"
  # shellcheck disable=SC2086
  ./setup files reset $paths || true
}

if [[ ${1:-} == --check ]]; then
  # Read-only preview: what the author and the overlay changed, and whether my patches
  # would still apply to the author's NEW version (tried on a temporary copy).
  # Exit 1 when a patch would not apply. CHECK_ALWAYS=1 tests the patches even with no news.
  rc=0
  git fetch --quiet origin || warn "fetch of the author's clone failed; using the local refs"
  git -C "$HERE" fetch --quiet origin || warn "fetch of impasto-local failed; using the local refs"
  a=$(git rev-list --count HEAD..origin/main 2>/dev/null || echo 0)
  o=$(git -C "$HERE" rev-list --count HEAD..origin/main 2>/dev/null || echo 0)
  echo "impasto (author): $a new commit(s)"
  (( a == 0 )) || git log --oneline --no-decorate HEAD..origin/main | head -15 | sed 's/^/  /'
  echo "impasto-local:    $o new commit(s)"
  (( o == 0 )) || git -C "$HERE" log --oneline --no-decorate HEAD..origin/main | head -15 | sed 's/^/  /'
  [[ -z $(git -C "$HERE" status --porcelain) ]] || warn "impasto-local has uncommitted changes (the pull uses --autostash)"
  unpushed=$(git -C "$HERE" rev-list --count origin/main..HEAD 2>/dev/null || echo 0)
  (( unpushed == 0 )) || warn "impasto-local has $unpushed commit(s) not pushed to GitHub"
  if (( a > 0 || o > 0 )) || [[ ${CHECK_ALWAYS:-0} == 1 ]]; then
    tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
    git archive origin/main home/.config/quickshell | tar -x -C "$tmp"
    pdir=$HERE/patches/quickshell
    if (( o > 0 )); then
      mkdir -p "$tmp/p"
      git -C "$HERE" archive origin/main patches/quickshell | tar -x -C "$tmp/p"
      pdir=$tmp/p/patches/quickshell
    fi
    for p in "$pdir"/*.patch; do
      if patch -p4 -s -d "$tmp/home/.config/quickshell" < "$p" >/dev/null 2>&1; then
        echo "  patch ok:        $(basename "$p")"
      else
        warn "  WILL NOT APPLY:  $(basename "$p")  (the author changed this part)"; rc=1
      fi
    done
  else
    echo "nothing new; the patches stay as they are"
  fi
  exit $rc
fi

mode=full
if [[ ${1:-} == --after-system-update ]]; then mode=hook; shift; fi

if [[ $mode == full ]]; then
  restore_patched
  echo "==> ./setup update"
  ./setup update "$@"
  echo "==> overlay"
  rc=0
  "$HERE/apply.sh" --no-packages || rc=1
  echo "==> restarting quickshell"
  "$HERE/restart-shell.sh" || rc=1
  exit $rc
fi

echo "==> checking for new commits"
git fetch --quiet origin || warn "fetch of the author's clone failed; using the local refs"
author_new=$(git rev-list --count HEAD..origin/main 2>/dev/null || echo 0)
git -C "$HERE" fetch --quiet origin || warn "fetch of impasto-local failed; using the local refs"
overlay_new=$(git -C "$HERE" rev-list --count HEAD..origin/main 2>/dev/null || echo 0)
echo "impasto (author): $author_new new commit(s); impasto-local: $overlay_new new commit(s)"

rc=0
changed=0
if (( author_new > 0 )); then
  restore_patched
  echo "==> ./setup update"
  ./setup update || rc=1
  changed=1
else
  echo "==> the author's impasto did not change; skipping ./setup update"
  if [[ ${HYPR_CHANGED:-0} == 1 ]]; then
    echo "==> rebuilding the plugins after the Hyprland update"
    ./setup plugins || rc=1
  fi
fi

if (( overlay_new > 0 )); then
  echo "==> pulling impasto-local"
  git -C "$HERE" pull --rebase --autostash origin main || rc=1
  changed=1
fi

if (( changed > 0 )); then
  echo "==> overlay"
  "$HERE/apply.sh" --no-packages || rc=1
  echo "==> restarting quickshell"
  "$HERE/restart-shell.sh" || rc=1
else
  echo "==> overlay unchanged; patches already in place"
fi
exit $rc
