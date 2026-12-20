#!/usr/bin/env bash
# Prepare branches for future Launchpad merge proposals against the
# Ubuntu Unity source package repositories.
#
# For each package this script:
#   - fetches the ubuntu/resolute branch at the pinned commit from README.md;
#   - applies the stable fixups patches, one commit per patch;
#   - adds a debian/changelog entry with the next Ubuntu revision;
#   - writes the branch as fixups/resolute and exports the commits as patches.
#
# The target repositories are lp:ubuntu/+source/<package>, branch
# ubuntu/resolute. Nothing is pushed automatically.
#
# Usage: scripts/mp-prepare.sh [output-dir]
# Environment: SERIES (default: resolute), BRANCH (default: fixups/resolute),
#              PACKAGES (space-separated subset, default: all)
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:-/var/tmp/ubuntu-unity-mp}"
SERIES="${SERIES:-resolute}"
BRANCH="${BRANCH:-fixups/resolute}"
PACKAGES="${PACKAGES:-all}"
LP="https://git.launchpad.net/ubuntu/+source"
WORK="$OUT/work"
EXPORT="$OUT/patches"

export DEBFULLNAME="${DEBFULLNAME:-Ariel Closs Novais}"
export DEBEMAIL="${DEBEMAIL:-arielcloss@gmail.com}"
export LC_ALL="${LC_ALL:-C.UTF-8}"

declare -A PINS=(
  [unity]="b786511ab84722c3ede0286f85a95c5e8769a17f"
  [unity-greeter]="025eb0cb150d0fbc5e0466449803baa547d4ebe7"
  [unity-settings-daemon]="4902530ad071fce5e14573d4ae8a07acc281863c"
  [indicator-bluetooth]="3540ba215ffbb117d899e24b6fb5192176518e31"
  [indicator-printers]="c5e42e6ad97f95861d59073ba8d7d63edf857bd2"
  [indicator-keyboard]="134e19512e147c13761fc269417cf542a2c396c9"
  [indicator-session]="d34d4b2bd8d4e093f1157254090a5b47888db30e"
  [unity-lens-photos]="5fc4583a69c27796cd2eab561caab4e2e2c9f033"
  [unity-scope-home]="fb12d1285d1cd1ea67c54956a8b4bb286ee5abe6"
  [nux]="21899c2d5905b6714e1c85bf32c01dfb55ccb970"
  [compiz]="d0e41f0410324a31d1a66580b3da9e8d4978103e"
)
ALL_PACKAGES=(unity unity-greeter unity-settings-daemon indicator-bluetooth indicator-printers indicator-keyboard indicator-session unity-lens-photos unity-scope-home nux compiz)

log() { printf '\n== %s\n' "$*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

rm -rf "$WORK" "$EXPORT"
mkdir -p "$WORK" "$EXPORT"

fetch_package() {
  local pkg="$1" dir="$WORK/$1" sha="${PINS[$1]}"
  mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" remote add origin "$LP/$pkg"
  git -C "$dir" fetch -q --depth 1 origin "$sha"
  git -C "$dir" checkout -q -B "$BRANCH" FETCH_HEAD
  [[ "$(git -C "$dir" rev-parse HEAD)" == "$sha" ]] || fail "$pkg: HEAD does not match $sha"
}

apply_fix() {
  local pkg="$1" rel="$2" subject="$3" body="${4:-}" dir="$WORK/$1"
  git -C "$dir" apply --whitespace=nowarn "$ROOT/patches/$rel"
  git -C "$dir" add -A
  if [[ -n "$body" ]]; then
    git -C "$dir" -c user.name="$DEBFULLNAME" -c user.email="$DEBEMAIL" \
      commit -q -m "$subject" -m "$body"
  else
    git -C "$dir" -c user.name="$DEBFULLNAME" -c user.email="$DEBEMAIL" \
      commit -q -m "$subject"
  fi
  printf '  commit %s: %s\n' "$pkg" "$subject"
}

apply_fixes() {
  case "$1" in
    unity)
      apply_fix unity "unity/0001-Fix-shutdown-reboot-methods-and-python-escape-warnings.patch" \
        "Fix shutdown/reboot methods and Python escape warnings" "GitLab: #222"
      apply_fix unity "unity/0002-Remove-obsolete-unity-autopilot-package.patch" \
        "Remove obsolete unity-autopilot package" "GitLab: #197, #184"
      apply_fix unity "unity/0004-Fix-ThumbnailGenerator-destructor-crash.patch" \
        "Fix ThumbnailGenerator destructor crash" \
        "Join only created threads and initialize the management thread fields."
      apply_fix unity "unity/0005-Use-ccsContextDestroy-in-config-tools.patch" \
        "Use ccsContextDestroy in Compiz config tools" \
        "Release the Compiz backend with the context."
      apply_fix unity "unity/0006-Use-libpcre2-in-nux-pkgconfig-during-build.patch" \
        "Use libpcre2 in local nux pkg-config file during build"
      ;;
    unity-greeter)
      apply_fix unity-greeter "unity-greeter/0001-Fix-lightdm-and-network-manager-build-deps.patch" \
        "Fix lightdm and network-manager build dependencies" "GitLab: #217, #219"
      ;;
    unity-settings-daemon)
      apply_fix unity-settings-daemon "unity-settings-daemon/0001-Do-not-abort-on-touchscreen-mapping-failure.patch" \
        "Do not abort on touchscreen mapping failure" "GitLab: #218, LP: #2178576"
      apply_fix unity-settings-daemon "unity-settings-daemon/0002-Fix-g_queue_free_full-callback.patch" \
        "Fix g_queue_free_full callback for GCC 15"
      apply_fix unity-settings-daemon "unity-settings-daemon/0003-resolute-Migrate-from-CDBS-to-DebHelper.patch" \
        "Migrate Resolute packaging from CDBS to DebHelper" "GitLab: #149, LP: #2143760"
      ;;
    indicator-bluetooth)
      apply_fix indicator-bluetooth "indicator-bluetooth/0001-Add-systemd-dev-to-Build-Depends.patch" \
        "Add systemd-dev to Build-Depends" "GitLab: #221, LP: #2153375, #183"
      ;;
    indicator-printers)
      apply_fix indicator-printers "indicator-printers/0001-Add-systemd-dev-to-Build-Depends.patch" \
        "Add systemd-dev to Build-Depends" "GitLab: #221, LP: #2153375"
      ;;
    indicator-keyboard)
      apply_fix indicator-keyboard "indicator-keyboard/0001-resolute-lightdm-build-dep.patch" \
        "Fix lightdm build dependencies on Resolute" "GitLab: #217, LP: #2170310"
      ;;
    indicator-session)
      apply_fix indicator-session "indicator-session/0001-Look-up-display-session-from-logind-and-LightDM.patch" \
        "Look up display session from logind and LightDM" "GitLab: #223"
      apply_fix indicator-session "indicator-session/0002-Require-CMake-3.5.patch" \
        "Require CMake 3.5"
      ;;
    unity-lens-photos)
      apply_fix unity-lens-photos "unity-lens-photos/0001-Drop-obsolete-Picasa-scope-and-libgdata.patch" \
        "Drop obsolete Picasa scope and libgdata dependency" "GitLab: #220, LP: #2134366"
      apply_fix unity-lens-photos "unity-lens-photos/0002-Port-from-libsoup2-to-libsoup3.patch" \
        "Port from libsoup2 to libsoup3" "GitLab: #131, LP: #2069962"
      ;;
    unity-scope-home)
      apply_fix unity-scope-home "unity-scope-home/0001-Remove-leftover-libsoup-build-dependency.patch" \
        "Remove leftover libsoup build dependency" "GitLab: #131, LP: #2069962"
      ;;
    nux)
      apply_fix nux "nux/0001-resolute-Add-clean-room-Unicode-conversions.patch" \
        "Add clean-room Unicode conversions" "GitLab: #163, LP: #2147049"
      apply_fix nux "nux/0002-resolute-Use-libpcre2-in-nux-pc.patch" \
        "Use libpcre2 in nux.pc"
      ;;
    compiz)
      apply_fix compiz "compiz/0001-Fix-profile-setter-crash-on-context-free.patch" \
        "Fix profile setter crash on context free" \
        "Disconnect GSettings change handlers before the context is freed."
      ;;
    *) fail "no patch rule for $1" ;;
  esac
}

changelog_bullets() {
  case "$1" in
    unity)
      cat <<'EOF'
  * Fix the shutdown and reboot methods (RequestReboot/RequestShutdown) and
    Python escape warnings. (GitLab #222)
  * Remove the obsolete unity-autopilot package. (GitLab #197, #184)
  * Fix the ThumbnailGenerator destructor crash on shell screen destruction.
  * Use ccsContextDestroy() in the Compiz config tools so the backend is
    released with the context.
  * Use libpcre2 in the local nux pkg-config file during build.
EOF
      ;;
    unity-greeter)
      cat <<'EOF'
  * Build-depend on liblightdm-gobject-dev and lightdm-vala instead of
    liblightdm-gobject-1-dev. (GitLab #217, LP: #2170310)
  * Replace Recommends: network-manager-gnome with network-manager-applet
    and nm-connection-editor. (GitLab #219)
EOF
      ;;
    unity-settings-daemon)
      cat <<'EOF'
  * Do not abort on touchscreen mapping failure; warn and clear the GError.
    (GitLab #218, LP: #2178576)
  * Fix the g_queue_free_full() callback signature for GCC 15.
  * Migrate the Resolute packaging from CDBS to DebHelper. (GitLab #149,
    LP: #2143760)
EOF
      ;;
    indicator-bluetooth)
      cat <<'EOF'
  * Add systemd-dev to Build-Depends so the systemd user service is
    generated. (GitLab #221, LP: #2153375, #183)
EOF
      ;;
    indicator-printers)
      cat <<'EOF'
  * Add systemd-dev to Build-Depends so the systemd user service is
    generated. (GitLab #221, LP: #2153375)
EOF
      ;;
    indicator-keyboard)
      cat <<'EOF'
  * Build-depend on liblightdm-gobject-dev and lightdm-vala instead of
    liblightdm-gobject-1-dev. (GitLab #217, LP: #2170310)
EOF
      ;;
    indicator-session)
      cat <<'EOF'
  * Look up the display session from logind and LightDM for systemd --user.
    (GitLab #223)
  * Require CMake 3.5, compatible with CMake 4.2.
EOF
      ;;
    unity-lens-photos)
      cat <<'EOF'
  * Drop the obsolete Picasa scope and the libgdata dependency. (GitLab #220,
    LP: #2134366)
  * Port the Flickr and Facebook scopes from libsoup2 to libsoup3.
    (GitLab #131, LP: #2069962)
EOF
      ;;
    unity-scope-home)
      cat <<'EOF'
  * Remove the leftover libsoup-gnome2.4-dev build dependency.
    (GitLab #131, LP: #2069962)
EOF
      ;;
    nux)
      cat <<'EOF'
  * d/p/remove_unicode_licensed.patch: replace the non-free Unicode
    conversions with clean-room LGPL code. (GitLab #163, LP: #2147049)
  * d/p/migrate-to-libpcre2.patch: add the libpcre2-8 requirement to
    Nux/nux.pc.in.
EOF
      ;;
    compiz)
      cat <<'EOF'
  * Disconnect the GSettings change handlers before the context is freed, so
    compiz-config-profile-setter does not crash on profile changes.
EOF
      ;;
    *) fail "no changelog rule for $1" ;;
  esac
}

add_changelog() {
  local pkg="$1" dir="$WORK/$1" old next new date_str bullets
  old="$(dpkg-parsechangelog -l "$dir/debian/changelog" -S Version)"
  [[ "$old" =~ -0ubuntu([0-9]+)$ ]] || fail "$pkg: version $old has no -0ubuntuN revision"
  next=$((BASH_REMATCH[1] + 1))
  new="${old%-0ubuntu*}-0ubuntu${next}"
  date_str="$(LC_ALL=C date -u -R)"
  bullets="$(changelog_bullets "$pkg")"

  PKG="$pkg" NEWVER="$new" SERIES="$SERIES" BULLETS="$bullets" \
  DATE_STR="$date_str" DEBFULLNAME="$DEBFULLNAME" DEBEMAIL="$DEBEMAIL" \
  python3 - "$dir/debian/changelog" <<'PY'
import os, sys
path = sys.argv[1]
old = open(path, encoding="utf-8").read()
entry = (
    f"{os.environ['PKG']} ({os.environ['NEWVER']}) {os.environ['SERIES']}; urgency=medium\n\n"
    f"{os.environ['BULLETS'].rstrip()}\n\n"
    f" -- {os.environ['DEBFULLNAME']} <{os.environ['DEBEMAIL']}>  {os.environ['DATE_STR']}\n\n"
)
open(path, "w", encoding="utf-8").write(entry + old)
PY
  git -C "$dir" add debian/changelog
  git -C "$dir" -c user.name="$DEBFULLNAME" -c user.email="$DEBEMAIL" \
    commit -q -m "Update changelog for $new"
  printf '  changelog %s: %s -> %s\n' "$pkg" "$old" "$new"
  printf '%s\t%s\t%s\t%s\n' "$pkg" "$old" "$new" "${PINS[$pkg]}" >> "$OUT/versions.tsv"
}

if [[ "$PACKAGES" == "all" ]]; then
  SELECTED=("${ALL_PACKAGES[@]}")
else
  read -r -a SELECTED <<< "$PACKAGES"
fi

log "Fetching Resolute source branches"
for pkg in "${SELECTED[@]}"; do
  [[ -n "${PINS[$pkg]:-}" ]] || fail "unknown package: $pkg"
  fetch_package "$pkg"
  echo "  fetched $pkg ${PINS[$pkg]:0:12}"
done

log "Applying stable fixups patches as commits"
for pkg in "${SELECTED[@]}"; do
  apply_fixes "$pkg"
done

log "Adding debian/changelog entries"
: > "$OUT/versions.tsv"
for pkg in "${SELECTED[@]}"; do
  add_changelog "$pkg"
done

log "Exporting patch series"
for pkg in "${SELECTED[@]}"; do
  dir="$WORK/$pkg"
  mkdir -p "$EXPORT/$pkg"
  base="${PINS[$pkg]}"
  git -C "$dir" format-patch -q --no-stat -o "$EXPORT/$pkg" "$base..$BRANCH"
  git -C "$dir" diff --stat "$base..$BRANCH" > "$OUT/$pkg.diffstat"
  echo "  exported $pkg ($(git -C "$dir" rev-list --count "$base..$BRANCH") commits)"
done

log "Prepared branches in $WORK (branch $BRANCH)"
ls -la "$OUT"
printf '\nTarget: lp:ubuntu/+source/<package> branch ubuntu/resolute\n'
printf 'Reviewer: https://launchpad.net/~ubuntu-unity-devs\n'
printf 'See docs/merge-proposals.md for push and merge proposal steps.\n'
