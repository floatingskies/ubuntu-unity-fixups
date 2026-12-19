#!/usr/bin/env bash
# Apply the fixups patches to already checked-out upstream source trees.
# Usage: scripts/apply.sh [--experimental] <upstream-root> [repo ...]
# The upstream root must contain directories such as unity/, nux/, indicator-session/.
# Experimental patches (FindCompiz and unity-greeter cursor) are skipped unless
# --experimental is given.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

usage() {
  echo "usage: $0 [--experimental] <upstream-root> [repo ...]" >&2
}

WITH_EXPERIMENTAL=0
while [[ $# -gt 0 && "$1" == -* ]]; do
  case "$1" in
    --experimental) WITH_EXPERIMENTAL=1; shift ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $1" >&2; usage; exit 2 ;;
  esac
done
if [[ $# -lt 1 ]]; then
  usage
  exit 2
fi

BASE="$1"
shift
if [[ $# -gt 0 ]]; then
  REPOS=("$@")
else
  REPOS=(unity unity-greeter unity-settings-daemon indicator-bluetooth indicator-printers indicator-keyboard indicator-session unity-lens-photos unity-scope-home nux compiz)
fi

shopt -s nullglob

apply_one() {
  local repo="$1" patch="$2"
  git -C "$BASE/$repo" apply --check "$patch"
  git -C "$BASE/$repo" apply "$patch"
  echo "applied $repo: $(basename "$patch")"
}

apply_dir() {
  local repo="$1" dir="$2"
  [[ -d "$dir" ]] || return 0
  local p
  for p in "$dir"/*.patch; do
    apply_one "$repo" "$p"
  done
}

for repo in "${REPOS[@]}"; do
  [[ -d "$BASE/$repo" ]] || { echo "skip $repo: directory not found" >&2; continue; }
  case "$repo" in
    unity|unity-greeter|indicator-bluetooth|indicator-printers|indicator-session|unity-lens-photos|unity-scope-home|compiz)
      apply_dir "$repo" "$ROOT/patches/$repo"
      if [[ "$WITH_EXPERIMENTAL" == 1 ]]; then
        apply_dir "$repo" "$ROOT/patches/experimental/$repo"
      fi
      ;;
    unity-settings-daemon)
      apply_one unity-settings-daemon "$ROOT/patches/unity-settings-daemon/0001-Do-not-abort-on-touchscreen-mapping-failure.patch"
      apply_one unity-settings-daemon "$ROOT/patches/unity-settings-daemon/0002-Fix-g_queue_free_full-callback.patch"
      if grep -q 'include /usr/share/cdbs/' "$BASE/$repo/debian/rules"; then
        apply_one unity-settings-daemon "$ROOT/patches/unity-settings-daemon/0003-resolute-Migrate-from-CDBS-to-DebHelper.patch"
      else
        echo "skip unity-settings-daemon: 0003 DebHelper migration (debian/rules already uses dh)"
      fi
      if [[ "$WITH_EXPERIMENTAL" == 1 ]]; then
        apply_dir "$repo" "$ROOT/patches/experimental/$repo"
      fi
      ;;
    indicator-keyboard)
      if grep -q '^ *lightdm-vala,$' "$BASE/$repo/debian/control"; then
        apply_one indicator-keyboard "$ROOT/patches/indicator-keyboard/0001-stonking-tenacious-build-deps.patch"
      else
        apply_one indicator-keyboard "$ROOT/patches/indicator-keyboard/0001-resolute-lightdm-build-dep.patch"
      fi
      ;;
    nux)
      if [[ -f "$BASE/$repo/debian/patches/remove_unicode_licensed.patch" ]]; then
        apply_one nux "$ROOT/patches/nux/0001-stonking-tenacious-Replace-nonfree-Unicode-conversions.patch"
      else
        apply_one nux "$ROOT/patches/nux/0001-resolute-Add-clean-room-Unicode-conversions.patch"
        apply_one nux "$ROOT/patches/nux/0002-resolute-Use-libpcre2-in-nux-pc.patch"
      fi
      ;;
    *)
      echo "no rule for $repo" >&2
      exit 1
      ;;
  esac
done

if [[ "$WITH_EXPERIMENTAL" != 1 ]]; then
  echo "Experimental patches were not applied. Use --experimental to include patches/experimental/."
fi
echo "Done. Remember: for unity-scope-home, run QUILT_PATCHES=debian/patches quilt push -a before building. For nux, verify the debian/patches/remove_unicode_licensed.patch with the package build or 'git apply debian/patches/remove_unicode_licensed.patch' in a test copy."
