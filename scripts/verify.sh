#!/usr/bin/env bash
# Verify every patch in patches/ against pinned upstream Launchpad source trees.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WORK="${WORKDIR:-$(mktemp -d /tmp/uu-fixups-verify.XXXXXX)}"
if [[ -z "${KEEP:-}" ]]; then
  trap 'rm -rf "$WORK"' EXIT
fi

LP="https://git.launchpad.net/ubuntu/+source"
PASS=0

log() { printf '\n== %s\n' "$*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }
ok() { PASS=$((PASS + 1)); printf 'ok: %s\n' "$*"; }

fetch_repo() {
  local name="$1" url="$2" sha="$3"
  local dir="$WORK/$name"
  mkdir -p "$dir"
  git -C "$dir" init -q
  git -C "$dir" remote add origin "$url"
  git -C "$dir" fetch -q --depth 1 origin "$sha"
  git -C "$dir" checkout -q FETCH_HEAD
  [[ "$(git -C "$dir" rev-parse HEAD)" == "$sha" ]] || fail "$name: HEAD different from $sha"
}

apply_patch() {
  local repo="$1" patch="$2"
  git -C "$WORK/$repo" apply --check "$patch" || fail "$repo: $(basename "$patch") does not apply"
  git -C "$WORK/$repo" apply --whitespace=nowarn "$patch" || fail "$repo: could not apply $(basename "$patch")"
  ok "$repo: applied $(basename "$patch")"
}

compile_py() {
  local f
  for f in "$@"; do
    python3 -c 'import sys; compile(open(sys.argv[1]).read(), sys.argv[1], "exec")' "$f" \
      || fail "python syntax error in $f"
  done
}

compile_nux() {
  local repo="$1" label="$2"
  mkdir -p "$WORK/nuxstub-$label"
  cat > "$WORK/nuxstub-$label/NuxCore.h" <<'STUB'
#include <cstring>
#include <cstddef>
#include "NuxCore/Character/NUni.h"
STUB
  g++ -std=c++14 -Wall -Wextra -Werror \
      -I"$WORK/nuxstub-$label" -I"$WORK/$repo" \
      "$WORK/$repo/NuxCore/Character/NUni.cpp" "$ROOT/tests/test_nuni.cpp" \
      -o "$WORK/test_nuni-$label"
  "$WORK/test_nuni-$label"
  ok "nux ($label): NUni.cpp compiles with -Werror and clean-room tests pass"
}

log "Fetching pinned upstream source trees into $WORK"
fetch_repo unity "$LP/unity" b786511ab84722c3ede0286f85a95c5e8769a17f
fetch_repo unity-greeter "$LP/unity-greeter" 025eb0cb150d0fbc5e0466449803baa547d4ebe7
fetch_repo unity-settings-daemon "$LP/unity-settings-daemon" a4285410b805a126d6b0eb043e768cb4dae8d6ff
fetch_repo unity-settings-daemon-resolute "$LP/unity-settings-daemon" 4902530ad071fce5e14573d4ae8a07acc281863c
fetch_repo indicator-bluetooth "$LP/indicator-bluetooth" 3540ba215ffbb117d899e24b6fb5192176518e31
fetch_repo indicator-printers "$LP/indicator-printers" c5e42e6ad97f95861d59073ba8d7d63edf857bd2
fetch_repo indicator-keyboard "$LP/indicator-keyboard" dc3fd5db0771f5c9bf96478299e6c89b0987f234
fetch_repo indicator-keyboard-resolute "$LP/indicator-keyboard" 134e19512e147c13761fc269417cf542a2c396c9
fetch_repo indicator-session "$LP/indicator-session" d34d4b2bd8d4e093f1157254090a5b47888db30e
fetch_repo unity-lens-photos "$LP/unity-lens-photos" 5fc4583a69c27796cd2eab561caab4e2e2c9f033
fetch_repo unity-scope-home "$LP/unity-scope-home" fb12d1285d1cd1ea67c54956a8b4bb286ee5abe6
fetch_repo nux "$LP/nux" 2c1878a8dae9c63ccc1efb9fad0943d14fe782a6
fetch_repo nux-resolute "$LP/nux" 21899c2d5905b6714e1c85bf32c01dfb55ccb970
fetch_repo compiz "$LP/compiz" d0e41f0410324a31d1a66580b3da9e8d4978103e
ok "all pinned commits fetched"

log "scripts/apply.sh (stable patches, experimental excluded)"
DEVEL_REPOS=(unity unity-greeter unity-settings-daemon indicator-bluetooth indicator-printers indicator-keyboard indicator-session unity-lens-photos unity-scope-home nux compiz)
mkdir -p "$WORK/apply-devel"
for r in "${DEVEL_REPOS[@]}"; do
  cp -a "$WORK/$r" "$WORK/apply-devel/$r"
done
"$ROOT/scripts/apply.sh" "$WORK/apply-devel" > "$WORK/apply-devel.log" || fail "apply.sh failed on devel trees"
grep -q 'CallGnomeSessionMethod("RequestReboot"' "$WORK/apply-devel/unity/UnityCore/GnomeSessionManager.cpp" || fail "apply.sh: unity patch missing"
[[ ! -e "$WORK/apply-devel/unity/cmake/FindCompiz.cmake" ]] || fail "apply.sh applied experimental FindCompiz patch by default"
grep -q '^ *liblightdm-gobject-dev ' "$WORK/apply-devel/unity-greeter/debian/control" || fail "apply.sh: unity-greeter stable patch missing"
if grep -q 'gtk-cursor-theme-name' "$WORK/apply-devel/unity-greeter/src/unity-greeter.vala"; then fail "apply.sh applied experimental cursor patch by default"; fi
grep -q '^ *gir1\.2-soup-3\.0,$' "$WORK/apply-devel/unity-lens-photos/debian/control" || fail "apply.sh: unity-lens-photos libsoup3 patch missing"
if grep -q '^ *libsoup-gnome2\.4-dev,$' "$WORK/apply-devel/unity-scope-home/debian/control"; then fail "apply.sh: unity-scope-home libsoup build-dep still present"; fi
if grep -q 'Soup\.SessionAsync' "$WORK/apply-devel/unity-lens-photos/src/"*.py; then fail "apply.sh: unity-lens-photos still uses Soup2"; fi
grep -q '^ *systemd-dev,$' "$WORK/apply-devel/indicator-bluetooth/debian/control" || fail "apply.sh: indicator-bluetooth patch missing"
[[ ! -e "$WORK/apply-devel/unity/debian/unity-autopilot.install" ]] || fail "apply.sh: unity-autopilot.install still exists"
grep -q 'Nux/nux.pc.in' "$WORK/apply-devel/nux/debian/patches/migrate-to-libpcre2.patch" || fail "apply.sh: nux libpcre2 pc patch missing"
grep -q 'ccsGSettingsBackendDisconnectSettingsList (priv, backend)' "$WORK/apply-devel/compiz/compizconfig/gsettings/gsettings_backend_shared/ccs_gsettings_backend.c" || fail "apply.sh: compiz signal disconnect patch missing"
grep -q 'ccsContextDestroy (context)' "$WORK/apply-devel/unity/tools/compiz_config_profile_setter.c" || fail "apply.sh: unity profile setter destroy patch missing"
ok "apply.sh applies the stable patches and does not touch experimental ones"

mkdir -p "$WORK/apply-exp"
for r in "${DEVEL_REPOS[@]}"; do
  cp -a "$WORK/$r" "$WORK/apply-exp/$r"
done
"$ROOT/scripts/apply.sh" --experimental "$WORK/apply-exp" > "$WORK/apply-exp.log" || fail "apply.sh --experimental failed"
[[ -f "$WORK/apply-exp/unity/cmake/FindCompiz.cmake" ]] || fail "apply.sh --experimental: FindCompiz patch missing"
grep -q 'gtk-cursor-theme-name' "$WORK/apply-exp/unity-greeter/src/unity-greeter.vala" || fail "apply.sh --experimental: greeter cursor patch missing"
ok "apply.sh --experimental applies the experimental patches"

log "scripts/apply.sh (Resolute branch detection)"
mkdir -p "$WORK/apply-resolute"
cp -a "$WORK/indicator-keyboard-resolute" "$WORK/apply-resolute/indicator-keyboard"
cp -a "$WORK/nux-resolute" "$WORK/apply-resolute/nux"
cp -a "$WORK/unity-settings-daemon-resolute" "$WORK/apply-resolute/unity-settings-daemon"
"$ROOT/scripts/apply.sh" "$WORK/apply-resolute" indicator-keyboard nux unity-settings-daemon > "$WORK/apply-resolute.log" || fail "apply.sh failed on resolute trees"
grep -q '^ *liblightdm-gobject-dev,$' "$WORK/apply-resolute/indicator-keyboard/debian/control" || fail "apply.sh resolute: liblightdm-gobject-dev missing"
grep -q '^ *lightdm-vala,$' "$WORK/apply-resolute/indicator-keyboard/debian/control" || fail "apply.sh resolute: lightdm-vala missing"
[[ -f "$WORK/apply-resolute/nux/debian/patches/remove_unicode_licensed.patch" ]] || fail "apply.sh resolute: nux internal patch missing"
grep -q 'Nux/nux.pc.in' "$WORK/apply-resolute/nux/debian/patches/migrate-to-libpcre2.patch" || fail "apply.sh resolute: nux libpcre2 pc patch missing"
grep -q 'dh \$@ --with autoreconf,translations' "$WORK/apply-resolute/unity-settings-daemon/debian/rules" || fail "apply.sh resolute: unity-settings-daemon DebHelper migration missing"
[[ ! -e "$WORK/apply-resolute/unity-settings-daemon/debian/compat" ]] || fail "apply.sh resolute: unity-settings-daemon debian/compat still exists"
ok "apply.sh detects the Resolute branches of indicator-keyboard, nux and unity-settings-daemon"

log "unity (#222, #197/#184, ThumbnailGenerator crash)"
apply_patch unity "$ROOT/patches/unity/0001-Fix-shutdown-reboot-methods-and-python-escape-warnings.patch"
apply_patch unity "$ROOT/patches/unity/0002-Remove-obsolete-unity-autopilot-package.patch"
git -C "$WORK/unity" apply --check "$ROOT/patches/unity/0004-Fix-ThumbnailGenerator-destructor-crash.patch" || fail "unity: 0004 does not apply"
git -C "$WORK/unity" apply --whitespace=nowarn "$ROOT/patches/unity/0004-Fix-ThumbnailGenerator-destructor-crash.patch" || fail "unity: could not apply 0004"
git -C "$WORK/unity" apply --check "$ROOT/patches/unity/0005-Use-ccsContextDestroy-in-config-tools.patch" || fail "unity: 0005 does not apply"
git -C "$WORK/unity" apply --whitespace=nowarn "$ROOT/patches/unity/0005-Use-ccsContextDestroy-in-config-tools.patch" || fail "unity: could not apply 0005"
apply_patch unity "$ROOT/patches/unity/0006-Use-libpcre2-in-nux-pkgconfig-during-build.patch"
grep -q 'libpcre2-8' "$WORK/unity/debian/rules" || fail "unity: nux pkgconfig build fix missing"
grep -q 'if (thumbnail_thread_)' "$WORK/unity/unity-shared/ThumbnailGenerator.cpp" || fail "unity: ThumbnailGenerator join guard missing"
grep -q 'if (management_thread_)' "$WORK/unity/unity-shared/ThumbnailGenerator.cpp" || fail "unity: management thread join guard missing"
grep -q 'management_thread_is_running_(false)' "$WORK/unity/unity-shared/ThumbnailGenerator.cpp" || fail "unity: management thread initialization missing"
grep -q 'ccsContextDestroy (context)' "$WORK/unity/tools/compiz_config_profile_setter.c" || fail "unity: profile setter does not release the backend"
if grep -q 'ccsFreeContext' "$WORK/unity/tools/compiz_config_profile_setter.c" "$WORK/unity/tools/unity_active_plugins_safety_check.cpp"; then fail "unity: config tools still use ccsFreeContext"; fi
if grep -Eq '^[[:space:]]{4}pthread_join\(thumbnail_thread_, NULL\);' "$WORK/unity/unity-shared/ThumbnailGenerator.cpp"; then fail "unity: unguarded ThumbnailGenerator join remains"; fi
python3 -W error::SyntaxWarning -c "compile(open('$WORK/unity/tools/unity.cmake').read(), 'tools/unity.cmake', 'exec')"
grep -q 'CallGnomeSessionMethod("RequestReboot"' "$WORK/unity/UnityCore/GnomeSessionManager.cpp" || fail "unity: RequestReboot missing"
grep -q 'CallGnomeSessionMethod("RequestShutdown"' "$WORK/unity/UnityCore/GnomeSessionManager.cpp" || fail "unity: RequestShutdown missing"
if grep -q 'CallGnomeSessionMethod("Reboot"\|CallGnomeSessionMethod("Shutdown"' "$WORK/unity/UnityCore/GnomeSessionManager.cpp"; then fail "unity: old session method remains"; fi
[[ "$(grep -c 'help=r"' "$WORK/unity/tools/unity.cmake")" -ge 4 ]] || fail "unity: raw help strings missing"
if grep -q '^Package: unity-autopilot$' "$WORK/unity/debian/control"; then fail "unity-autopilot package still declared"; fi
[[ ! -e "$WORK/unity/debian/unity-autopilot.install" ]] || fail "unity-autopilot.install still exists"
if grep -q 'tests/autopilot' "$WORK/unity/debian/rules"; then fail "autopilot install remains in debian/rules"; fi
ok "unity checks passed"

log "indicator-bluetooth / indicator-printers / indicator-keyboard (#221, #217)"
apply_patch indicator-bluetooth "$ROOT/patches/indicator-bluetooth/0001-Add-systemd-dev-to-Build-Depends.patch"
apply_patch indicator-printers "$ROOT/patches/indicator-printers/0001-Add-systemd-dev-to-Build-Depends.patch"
grep -q '^ *systemd-dev,$' "$WORK/indicator-bluetooth/debian/control" || fail "indicator-bluetooth: systemd-dev missing"
grep -q '^ *systemd-dev,$' "$WORK/indicator-printers/debian/control" || fail "indicator-printers: systemd-dev missing"
apply_patch indicator-keyboard "$ROOT/patches/indicator-keyboard/0001-stonking-tenacious-build-deps.patch"
grep -q '^ *systemd-dev,$' "$WORK/indicator-keyboard/debian/control" || fail "indicator-keyboard: systemd-dev missing"
grep -q '^ *liblightdm-gobject-dev,$' "$WORK/indicator-keyboard/debian/control" || fail "indicator-keyboard: liblightdm-gobject-dev missing"
apply_patch indicator-keyboard-resolute "$ROOT/patches/indicator-keyboard/0001-resolute-lightdm-build-dep.patch"
grep -q '^ *liblightdm-gobject-dev,$' "$WORK/indicator-keyboard-resolute/debian/control" || fail "indicator-keyboard resolute: liblightdm-gobject-dev missing"
grep -q '^ *lightdm-vala,$' "$WORK/indicator-keyboard-resolute/debian/control" || fail "indicator-keyboard resolute: lightdm-vala missing"
if grep -q 'liblightdm-gobject-1-dev' "$WORK/indicator-keyboard-resolute/debian/control"; then fail "indicator-keyboard resolute: old lightdm dep remains"; fi
ok "indicator packaging checks passed"

log "indicator-session (#223)"
apply_patch indicator-session "$ROOT/patches/indicator-session/0001-Look-up-display-session-from-logind-and-LightDM.patch"
apply_patch indicator-session "$ROOT/patches/indicator-session/0002-Require-CMake-3.5.patch"
grep -q 'indicator_session_util_get_seat_id' "$WORK/indicator-session/src/backend-dbus/utils.c" || fail "indicator-session: utils helper missing"
grep -q 'indicator_session_util_get_session_id' "$WORK/indicator-session/src/backend-dbus/guest.c" || fail "indicator-session: guest.c not updated"
grep -q 'indicator_session_util_get_dm_seat_path' "$WORK/indicator-session/src/backend-dbus/utils.h" || fail "indicator-session: utils.h prototype missing"
grep -Eq '^cmake_minimum_required \(VERSION 3\.[5-9]' "$WORK/indicator-session/CMakeLists.txt" || fail "indicator-session: CMake minimum is below 3.5"
if grep -Eq '^cmake_minimum_required \(VERSION [0-2]\.' "$WORK/indicator-session/CMakeLists.txt"; then fail "indicator-session: old CMake minimum remains"; fi
ok "indicator-session checks passed (CMake 4.2-compatible minimum; build not run here)"

log "unity-greeter (#217, #219)"
apply_patch unity-greeter "$ROOT/patches/unity-greeter/0001-Fix-lightdm-and-network-manager-build-deps.patch"
grep -q '^ *liblightdm-gobject-dev ' "$WORK/unity-greeter/debian/control" || fail "unity-greeter: liblightdm-gobject-dev missing"
grep -q '^ *lightdm-vala,$' "$WORK/unity-greeter/debian/control" || fail "unity-greeter: lightdm-vala missing"
grep -q '^ *network-manager-applet,$' "$WORK/unity-greeter/debian/control" || fail "unity-greeter: network-manager-applet missing"
grep -q '^ *nm-connection-editor,$' "$WORK/unity-greeter/debian/control" || fail "unity-greeter: nm-connection-editor missing"
if grep -q 'network-manager-gnome' "$WORK/unity-greeter/debian/control"; then fail "unity-greeter: network-manager-gnome remains"; fi
ok "unity-greeter checks passed (Vala build not run: valac not installed)"

log "unity-settings-daemon (#218, #149 status)"
apply_patch unity-settings-daemon "$ROOT/patches/unity-settings-daemon/0001-Do-not-abort-on-touchscreen-mapping-failure.patch"
apply_patch unity-settings-daemon-resolute "$ROOT/patches/unity-settings-daemon/0001-Do-not-abort-on-touchscreen-mapping-failure.patch"
apply_patch unity-settings-daemon "$ROOT/patches/unity-settings-daemon/0002-Fix-g_queue_free_full-callback.patch"
apply_patch unity-settings-daemon-resolute "$ROOT/patches/unity-settings-daemon/0002-Fix-g_queue_free_full-callback.patch"
apply_patch unity-settings-daemon-resolute "$ROOT/patches/unity-settings-daemon/0003-resolute-Migrate-from-CDBS-to-DebHelper.patch"
grep -q 'g_warning ("Touchscreen mapping failed' "$WORK/unity-settings-daemon/plugins/xrandr/gsd-xrandr-manager.c" || fail "unity-settings-daemon: warning missing"
if grep -q 'g_error ("Touchscreen mapping failed' "$WORK/unity-settings-daemon/plugins/xrandr/gsd-xrandr-manager.c"; then fail "unity-settings-daemon: aborting g_error remains"; fi
grep -q '&error' "$WORK/unity-settings-daemon/plugins/xrandr/gsd-xrandr-manager.c" || fail "unity-settings-daemon: GError passing not fixed"
grep -q 'static void signal_cache_free (gpointer data)' "$WORK/unity-settings-daemon/gnome-settings-daemon/gnome-settings-manager.c" || fail "unity-settings-daemon: GCC 15 callback fix missing"
if grep -q 'static void signal_cache_free (SignalCache \*cache)' "$WORK/unity-settings-daemon/gnome-settings-daemon/gnome-settings-manager.c"; then fail "unity-settings-daemon: incompatible g_queue_free_full callback remains"; fi
grep -q 'static void signal_cache_free (gpointer data)' "$WORK/unity-settings-daemon-resolute/gnome-settings-daemon/gnome-settings-manager.c" || fail "unity-settings-daemon resolute: GCC 15 callback fix missing"
grep -q 'dh \$@ --with autoreconf,translations' "$WORK/unity-settings-daemon/debian/rules" || fail "unity-settings-daemon: devel is not using dh"
grep -q 'dh \$@ --with autoreconf,translations' "$WORK/unity-settings-daemon-resolute/debian/rules" || fail "unity-settings-daemon resolute: DebHelper migration missing"
grep -q 'override_dh_auto_test' "$WORK/unity-settings-daemon-resolute/debian/rules" || fail "unity-settings-daemon resolute: unit tests are not disabled"
if grep -q 'include /usr/share/cdbs' "$WORK/unity-settings-daemon-resolute/debian/rules"; then fail "unity-settings-daemon resolute: cdbs include remains"; fi
grep -q -- '--libdir=/usr/lib --libexecdir=/usr/lib/unity-settings-daemon' "$WORK/unity-settings-daemon-resolute/debian/rules" || fail "unity-settings-daemon resolute: install paths missing in rules"
grep -q 'DEB_CFLAGS_MAINT_APPEND' "$WORK/unity-settings-daemon-resolute/debian/rules" || fail "unity-settings-daemon resolute: GCC 15 warning flags missing"
grep -q 'DEB_LDFLAGS_MAINT_APPEND' "$WORK/unity-settings-daemon-resolute/debian/rules" || fail "unity-settings-daemon resolute: link flags missing"
grep -q 'find debian/tmp -name .\*\.a. -delete' "$WORK/unity-settings-daemon-resolute/debian/rules" || fail "unity-settings-daemon resolute: static lib cleanup missing"
grep -q 'debhelper-compat (= 13)' "$WORK/unity-settings-daemon-resolute/debian/control" || fail "unity-settings-daemon resolute: debhelper-compat missing"
if grep -q -E 'cdbs|dh-migrations|libappindicator3-dev' "$WORK/unity-settings-daemon-resolute/debian/control"; then fail "unity-settings-daemon resolute: old/resolved build dependency remains"; fi
[[ ! -e "$WORK/unity-settings-daemon-resolute/debian/compat" ]] || fail "unity-settings-daemon resolute: debian/compat still exists"
grep -q '^usr/lib/udev/rules.d/61-gnome-settings-daemon-rfkill.rules$' "$WORK/unity-settings-daemon-resolute/debian/not-installed" || fail "unity-settings-daemon resolute: not-installed file missing"
ok "unity-settings-daemon checks passed (Resolute DebHelper migration; full build not run here)"

log "unity-lens-photos (#220, #131)"
apply_patch unity-lens-photos "$ROOT/patches/unity-lens-photos/0001-Drop-obsolete-Picasa-scope-and-libgdata.patch"
apply_patch unity-lens-photos "$ROOT/patches/unity-lens-photos/0002-Port-from-libsoup2-to-libsoup3.patch"
compile_py "$WORK/unity-lens-photos/setup.py" "$WORK/unity-lens-photos/build_i18n_ext.py" "$WORK/unity-lens-photos/src/"*.py
if grep -R -n -E 'gir1\.2-gdata|GData' "$WORK/unity-lens-photos/debian/control" "$WORK/unity-lens-photos/setup.py" "$WORK/unity-lens-photos/setup.cfg" "$WORK/unity-lens-photos/src" "$WORK/unity-lens-photos/data"; then
  fail "unity-lens-photos: gdata references remain"
fi
if grep -n -i 'picasa' "$WORK/unity-lens-photos/debian/control" "$WORK/unity-lens-photos/setup.py" "$WORK/unity-lens-photos/setup.cfg" "$WORK/unity-lens-photos/po/POTFILES.in" "$WORK/unity-lens-photos/unity-lens-photos.application.in" "$WORK/unity-lens-photos/src/"*.py "$WORK/unity-lens-photos/data/"*; then
  fail "unity-lens-photos: leftover Picasa references remain"
fi
[[ ! -e "$WORK/unity-lens-photos/src/unity_picasa_daemon.py" ]] || fail "picasa daemon still exists"
grep -q '^ *gir1\.2-soup-3\.0,$' "$WORK/unity-lens-photos/debian/control" || fail "unity-lens-photos: gir1.2-soup-3.0 missing"
if grep -q 'gir1\.2-soup-2\.4' "$WORK/unity-lens-photos/debian/control"; then fail "unity-lens-photos: gir1.2-soup-2.4 remains"; fi
if grep -n -E 'SoupGNOME|SessionAsync|queue_message|cancel_message|response_body|KnownStatusCode|\.status_code|\\.reason_phrase' \
    "$WORK/unity-lens-photos/src/unity_facebook_daemon.py" "$WORK/unity-lens-photos/src/unity_flickr_daemon.py"; then
  fail "unity-lens-photos: libsoup2 API remains"
fi
grep -q 'gi.require_version("Soup", "3.0")' "$WORK/unity-lens-photos/src/unity_facebook_daemon.py" || fail "unity-lens-photos: Soup 3.0 not requested (facebook)"
grep -q 'gi.require_version("Soup", "3.0")' "$WORK/unity-lens-photos/src/unity_flickr_daemon.py" || fail "unity-lens-photos: Soup 3.0 not requested (flickr)"
grep -q 'send_and_read_async' "$WORK/unity-lens-photos/src/unity_facebook_daemon.py" || fail "unity-lens-photos: async libsoup3 call missing (facebook)"
grep -q 'send_and_read_async' "$WORK/unity-lens-photos/src/unity_flickr_daemon.py" || fail "unity-lens-photos: async libsoup3 call missing (flickr)"
if python3 -c 'import gi; gi.require_version("Soup", "3.0"); from gi.repository import Soup' 2>/dev/null; then
  python3 "$ROOT/tests/test_soup3.py" | sed 's/^/  /'
  ok "unity-lens-photos: libsoup3 async smoke test passed against local HTTP server"
else
  echo "note: Soup 3.0 GObject bindings not installed; runtime smoke test skipped"
fi
ok "unity-lens-photos checks passed"

log "unity-scope-home (#131 leftover libsoup build dependency)"
git -C "$WORK/unity-scope-home" apply --whitespace=nowarn "$WORK/unity-scope-home/debian/patches/0001-Move-old-changes-to-a-patch.patch" \
  || fail "unity-scope-home: existing Debian old-changes patch does not apply"
git -C "$WORK/unity-scope-home" apply --whitespace=nowarn "$WORK/unity-scope-home/debian/patches/drop_smart_scopes_search_and_remove_libsoup.patch" \
  || fail "unity-scope-home: existing Debian libsoup-drop patch does not apply"
apply_patch unity-scope-home "$ROOT/patches/unity-scope-home/0001-Remove-leftover-libsoup-build-dependency.patch"
if grep -q 'libsoup' "$WORK/unity-scope-home/debian/control"; then fail "unity-scope-home: libsoup build dependency remains"; fi
if grep -n -E 'libsoup' "$WORK/unity-scope-home/configure.ac" "$WORK/unity-scope-home/src/Makefile.am" "$WORK/unity-scope-home/tests/unit/Makefile.am"; then
  fail "unity-scope-home: libsoup references remain in the build"
fi
if grep -q 'smart-scopes-search.vala' "$WORK/unity-scope-home/src/Makefile.am"; then fail "unity-scope-home: smart-scopes-search still compiled"; fi
grep -q '^  public const string PKGDATADIR = ' "$WORK/unity-scope-home/src/config.vala.in" || fail "unity-scope-home: PKGDATADIR is not public"
if grep -q '^  const string PKGDATADIR = ' "$WORK/unity-scope-home/src/config.vala.in"; then fail "unity-scope-home: private PKGDATADIR remains"; fi
ok "unity-scope-home checks passed (PKGDATADIR public via existing Debian patch; Vala build not run here)"

log "nux (#163, Stonking/Tenacious branch)"
apply_patch nux "$ROOT/patches/nux/0001-stonking-tenacious-Replace-nonfree-Unicode-conversions.patch"
grep -q '^--- a/Nux/nux.pc.in$' "$WORK/nux/debian/patches/migrate-to-libpcre2.patch" || fail "nux: nux.pc.in hunk missing from libpcre2 patch"
grep -q '^+Requires:.*libpcre2-8$' "$WORK/nux/debian/patches/migrate-to-libpcre2.patch" || fail "nux: nux.pc.in still requires libpcre"
git -C "$WORK/nux" apply --whitespace=nowarn "$WORK/nux/debian/patches/remove_unicode_licensed.patch" || fail "nux: debian/patches/remove_unicode_licensed.patch does not apply"
if grep -q -e 'Copyright 2001-2004 Unicode' -e 'Limitations on Rights to Redistribute' "$WORK/nux/NuxCore/Character/NUni.h" "$WORK/nux/NuxCore/Character/NUni.cpp"; then fail "nux: non-free Unicode notice remains"; fi
compile_nux nux stonking

log "nux (#163, Resolute branch backport)"
apply_patch nux-resolute "$ROOT/patches/nux/0001-resolute-Add-clean-room-Unicode-conversions.patch"
apply_patch nux-resolute "$ROOT/patches/nux/0002-resolute-Use-libpcre2-in-nux-pc.patch"
grep -q '^--- a/Nux/nux.pc.in$' "$WORK/nux-resolute/debian/patches/migrate-to-libpcre2.patch" || fail "nux-resolute: nux.pc.in hunk missing from libpcre2 patch"
grep -q '^+Requires:.*libpcre2-8$' "$WORK/nux-resolute/debian/patches/migrate-to-libpcre2.patch" || fail "nux-resolute: nux.pc.in still requires libpcre"
git -C "$WORK/nux-resolute" apply --whitespace=nowarn "$WORK/nux-resolute/debian/patches/remove_unicode_licensed.patch" || fail "nux-resolute: new debian patch does not apply"
if grep -q -e 'Copyright 2001-2004 Unicode' -e 'Limitations on Rights to Redistribute' "$WORK/nux-resolute/NuxCore/Character/NUni.h" "$WORK/nux-resolute/NuxCore/Character/NUni.cpp"; then fail "nux-resolute: non-free Unicode notice remains"; fi
compile_nux nux-resolute resolute

log "compiz (profile setter crash on context free)"
apply_patch compiz "$ROOT/patches/compiz/0001-Fix-profile-setter-crash-on-context-free.patch"
grep -q 'ccsGSettingsBackendDisconnectSettingsList' "$WORK/compiz/compizconfig/gsettings/gsettings_backend_shared/ccs_gsettings_backend.c" || fail "compiz: GSettings signal disconnect helper missing"
grep -q 'g_signal_handlers_disconnect_by_func (settings, gnomeGSettingsValueChanged' "$WORK/compiz/compizconfig/integration/gnome/gsettings/src/ccs_gnome_integration_gsettings_integrated_setting_factory.c" || fail "compiz: integrated setting signal disconnect missing"
if grep -q 'ccsDynamicBackendUnref (cPrivate->backend)' <(sed -n '/ccsFreeContextDefault/,/^}/p' "$WORK/compiz/compizconfig/libcompizconfig/src/main.c"); then fail "compiz: backend unref must stay in ccsContextDestroy"; fi
ok "compiz checks passed (profile setter crash fix; runtime test not run here)"

log "experimental patches (FindCompiz and unity-greeter cursor)"
apply_patch unity "$ROOT/patches/experimental/unity/0003-Add-local-FindCompiz-CMake-module.patch"
[[ -f "$WORK/unity/cmake/FindCompiz.cmake" ]] || fail "FindCompiz.cmake missing"
grep -q 'CMAKE_MODULE_PATH.*cmake' "$WORK/unity/CMakeLists.txt" || fail "CMAKE_MODULE_PATH missing"
apply_patch unity-greeter "$ROOT/patches/experimental/unity-greeter/0002-Reload-root-cursor-on-cursor-theme-change.patch"
grep -q 'gtk-cursor-theme-name' "$WORK/unity-greeter/src/unity-greeter.vala" || fail "unity-greeter: cursor theme signal missing"
grep -q 'gtk-cursor-theme-size' "$WORK/unity-greeter/src/unity-greeter.vala" || fail "unity-greeter: cursor size signal missing"
ok "experimental patches applied and content-checked (full builds not run)"

printf '\nAll checks passed (%d ok).\n' "$PASS"
