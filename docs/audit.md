# Ubuntu Unity Audit — 2026-12-18

This audit is a guide to help the Ubuntu Unity developers. It is not a criticism of the project or its maintainers. Ubuntu Unity has a small team; the goal is to show concrete bugs, packaging problems and next steps so the team can decide what to work on. Please do not use it to start arguments or to say that Ubuntu Unity is bad or being destroyed.

## 1. Method and sources

- Open issues in GitLab `ubuntu-unity/issue-tracker` (project `18754500`): 77 reviewed via API on 2026-12-18.
- Official code and packaging on Launchpad: `https://git.launchpad.net/ubuntu/+source/<package>`.
- Canonical bugs reviewed via API and official pages: LP #2134366, #2143760, #2146369, #2147049, #2153375, #2170310, #2173682, #2178576, #2069962.
- Repositories analyzed: `unity`, `unity-greeter`, `unity-settings-daemon`, `unity-session`, `unity-indicators`, `unity-lens-photos`, `nux`, and the Launchpad packages `indicator-bluetooth`, `indicator-printers`, `indicator-keyboard`, `indicator-session`, `unity-scope-home`, `compiz`.

The patches are against the pinned commits listed in `README.md`.

## 2. Failures found and fixes in this repository

### 2.1 `unity` — #222 + LP #2173682

**Failures:**

1. `tools/unity.cmake` uses `\ ` inside normal strings in `--advanced-debug`, `--compiz-path`, `--debug` and `--replace`. Python 3.12+ emits `SyntaxWarning` on every start of the script.
2. `UnityCore/GnomeSessionManager.cpp` calls `Reboot` and `Shutdown` on gnome-session; the correct names are `RequestReboot` and `RequestShutdown`. This causes the extra MATE window / reboot failure in Unity.
3. LP #2173682 reports a Tenacious FTBFS: `find_package (Compiz REQUIRED)` cannot find `FindCompiz.cmake` when the CMake module directory used to build Compiz differs from the CMake used for Unity.

**Fix:** patches `patches/unity/0001`, `0002`, `0004` and experimental `patches/experimental/unity/0003`.

- `0001`: raw strings `r"..."` and `RequestReboot`/`RequestShutdown` methods.
- `0002`: remove the `unity-autopilot` binary package, its `.install` file and the installation in `debian/rules` (#197); this also resolves #184 (`gir1.2-unity-5.0` no longer exists).
- `0003` (experimental): add a local pkg-config-based `cmake/FindCompiz.cmake` that loads the Compiz modules from `/usr/share/compiz/cmake`, and add `cmake/` to `CMAKE_MODULE_PATH`. `apply.sh` only applies it with `--experimental`. It was compiled in the Ubuntu 26.04 package build on 2026-12-18; runtime not tested.
- `0004`: fix the Compiz crash on logout/session end; see 2.13.

**Verification:** patches apply; `tools/unity.cmake` compiles without `SyntaxWarning`; content assertions pass. The full Unity package (including the experimental FindCompiz patch) was built and installed on Ubuntu 26.04 on 2026-12-18; the experimental patch has not been runtime-tested.

### 2.2 `indicator-bluetooth`, `indicator-printers`, `indicator-keyboard` — #221 + LP #2153375 + #183

**Failure:** `systemd-dev` is missing from `Build-Depends`; without it, the `/usr/lib/systemd/user/indicator-*.service` files are not generated. The Bluetooth indicator does not appear in the panel (#183).

**Fix:**

- `indicator-bluetooth` and `indicator-printers`: add `systemd-dev`.
- `indicator-keyboard`: add `systemd-dev` on the Stonking/Tenacious branch. On the Resolute branch the issue says this is not needed; the Resolute patch only handles lightdm (#217).

**Verification:** patches apply at the pinned commits; `debian/control` assertions pass. Package build not run.

### 2.3 `indicator-keyboard` and `unity-greeter` — #217 + LP #2170310

**Failure:** `Build-Depends: liblightdm-gobject-1-dev` uses the transitional Provides that will be removed. Also, the `Provides` prevents `lightdm-vala` from being installed when an alternative exists, which breaks Vala builds.

**Fix:**

- `unity-greeter`: change to `liblightdm-gobject-dev` and add `lightdm-vala`.
- `indicator-keyboard` (Stonking/Tenacious): change to `liblightdm-gobject-dev`; `lightdm-vala` was already present.
- `indicator-keyboard` (Resolute): change to `liblightdm-gobject-dev` and add `lightdm-vala` (the Resolute branch did not have that dependency).

**Verification:** patches apply on both branches; assertions pass. Vala build not run (no `valac`).

### 2.4 `unity-greeter` — #219

**Failure:** `Recommends: network-manager-gnome` broke because the package was split into `network-manager-applet` and `nm-connection-editor` (NBS/daily ISO error on Tenacious).

**Fix:** replace `network-manager-gnome` with `network-manager-applet` and `nm-connection-editor` in `debian/control`.

**Verification:** patch applies; control assertions pass.

### 2.5 `indicator-session` — #223

**Failure:** Debian/Ubuntu do not pass `XDG_SEAT`, `XDG_SESSION_ID` and `XDG_SEAT_PATH` to `systemd --user`. `indicator-session-service` cannot find the active session; "Show my name" has no name (#171) and user/guest switching fails.

**Fix:** patch extracted from issue #223 (source: c4pp4/gentoo-unity7 `look-up-display-session.patch`):

- add helpers in `src/backend-dbus/utils.c/.h` that query logind by UID and the LightDM session;
- `guest.c` and `users.c` now use the helpers;
- only look up outside a session (when `XDG_SESSION_ID` does not exist), avoiding switching to the wrong seat in a remote session.

**Verification:** applies cleanly and symbol assertions pass. C compilation was not run because the CMake-generated D-Bus headers are missing (`dbus-accounts.h` etc.).

### 2.6 `unity-settings-daemon` — #218 + LP #2178576

**Failure:** in `plugins/xrandr/gsd-xrandr-manager.c`, `map_touch_to_output()` declares `GError **error = NULL`, passes that pointer to `g_spawn_async()` and, if the spawn fails, calls `g_error("Touchscreen mapping failed")`. This aborts the daemon (SIGABRT) on laptops with a touchscreen; volume/brightness keys stop working.

**Fix:** use `GError *error = NULL`, pass `&error`, log with `g_warning()` and clear with `g_clear_error(&error)` instead of aborting. The patch applies to the devel (Stonking/Tenacious) and resolute branches.

**Verification:** applies at both commits; content assertions pass. The patched package was built and installed on Ubuntu 26.04 on 2026-12-18.

### 2.7 `unity-settings-daemon` — #149 + LP #2143760

**Status:** fixed. The `ubuntu/devel` branch (Stonking/Tenacious) already uses DebHelper (`dh $@ --with autoreconf,translations`). The `ubuntu/resolute` branch still used `include /usr/share/cdbs/...` and failed on Ubuntu 26.04 because `cdbs` 0.4.182 does not provide `utils.mk` and `class/autotools.mk`. Patch `patches/unity-settings-daemon/0003-resolute-Migrate-from-CDBS-to-DebHelper.patch` migrates the Resolute packaging to DebHelper.

**Fix (Resolute patch 0003):**

- `debian/rules`: replace CDBS with `dh $@ --with autoreconf,translations`; configure with `--libdir=/usr/lib --libexecdir=/usr/lib/unity-settings-daemon`; skip the upstream unit tests with `override_dh_auto_test` (they do not build `gsd-pnp-ids.h` on Launchpad, and the original CDBS packaging did not run them); move the shared libraries and pkg-config files to `debian/tmp/usr/lib/$(DEB_HOST_MULTIARCH)`; remove `.a`/`.la` files; add GCC 15 warning flags (`DEB_CFLAGS_MAINT_APPEND`) and linker flags (`DEB_LDFLAGS_MAINT_APPEND`).
- `debian/control`: use `debhelper-compat (= 13)`; remove `cdbs`, `dh-migrations` and the unused `libappindicator3-dev` build dependency; do not add `python-is-python3`.
- Remove `debian/compat`; add `debian/not-installed` entries for files that are not installed (`usr/lib/udev/rules.d/61-gnome-settings-daemon-rfkill.rules`, `usr/share/man/man1/unity-settings-daemon.1`, `usr/share/unity-settings-daemon-1.0/input-device-example.sh`).
- The old legacy Upstart session files are not installed; the package uses the systemd user service.

`scripts/apply.sh` applies patch 0003 only when the Resolute `debian/rules` still includes CDBS. A clean build on Ubuntu 26.04 on 2026-12-18 passed `dpkg-checkbuilddeps` and `DEB_BUILD_OPTIONS=nocheck dpkg-buildpackage -us -uc -b` without `-d`. The packages were installed and `unity-settings-daemon` runs as a systemd user service.

### 2.8 `nux` — #163 + LP #2147049

**Failures found in the current nux patch (Stonking/Tenacious):**

- The branch already has `debian/patches/remove_unicode_licensed.patch`, which deletes `NUni.cpp`, adds `icu_conversions.cpp` and requires `icu-uc` in `configure.ac`.
- `debian/control` does not have `libicu-dev` in `Build-Depends`.
- The ICU implementation does not update `sourceStart`/`targetStart`, computes buffer sizes incorrectly (`+1`, swapped types) and ignores `strictConversion`/`lenientConversion`.
- `NUni.h` still contains the Unicode, Inc. license text, so the policy violation does not go away by removing only the `.cpp`.

**Fix:** replace the `remove_unicode_licensed.patch` content with a clean-room (LGPL) implementation in `NUni.cpp` and clean `NUni.h`:

- own UTF-8 decoder/encoder, with validation for overlong, surrogate and > U+10FFFF;
- UTF-8/16/32 conversions with correct pointer updates, respecting `strict`/`lenient` and returning `conversionOK`, `sourceExhausted`, `targetExhausted`, `sourceIllegal`;
- keeps the hybrid `wchar_t` semantics used by Nux (on Linux, 32-bit `wchar_t`; on Windows, 16-bit);
- removes all Unicode license text from `NUni.h` and `NUni.cpp`;
- does not need ICU or a new build dependency.

**Two patches:**

- `patches/nux/0001-stonking-tenacious-...`: replaces the content of `debian/patches/remove_unicode_licensed.patch` on the devel branch (Stonking/Tenacious).
- `patches/nux/0001-resolute-...`: for the resolute branch, which does not have that patch yet (there was a policy exception for 26.04), adds the new patch and its line in `debian/patches/series`.

**Verification:** `git apply` of the outer patch and the internal patch passes; `NUni.cpp` compiles with `g++ -std=c++14 -Wall -Wextra -Werror` using a stub `NuxCore.h`; `tests/test_nuni.cpp` covers UTF-8/16/32 round-trip, non-BMP characters, `targetExhausted`, isolated surrogates, invalid/truncated UTF-8 and `tr_utf8_validate`. Full nux build not run (missing `sigc++`, boost, GTK etc.).

### 2.9 `unity-lens-photos` — #220 + LP #2134366

**Failure:** `libgdata` was abandoned and removed from Debian; the package depends on `gir1.2-gdata-0.0` and the Picasa scope uses `GData`. The Picasa scope also points to a discontinued service.

**Fix:** remove the Picasa scope/daemon and the `gir1.2-gdata-0.0` dependency; keep Shotwell, Flickr and Facebook. Removed files: `src/unity_picasa_daemon.py`, `data/picasa.scope.in`, `data/unity-scope-picasa.service`, `tests/manual/picasa-photos.txt`; changes in `setup.py` and `debian/control`.

**Verification:** patch applies; `python3 -m py_compile` passes on all remaining scripts; no `GData`/Picasa references remain in `debian/control`, `setup.py`, `src` and `data`. The `gir1.2-soup-2.4` dependency was ported in patch 0002 (see 2.11).

### 2.10 `unity-greeter` — #212 (experimental)

**Failure:** the login screen cursor uses the default theme/size because `unity-greeter` sets the root window cursor before `unity-settings-daemon` publishes `Gtk/CursorThemeName`/`Gtk/CursorThemeSize`. GDK does not reload the cursor afterwards.

**Fix:** experimental patch derived from closed MR `unity-greeter!2`, in `patches/experimental/unity-greeter/`: connects the `notify["gtk-cursor-theme-name"]` and `notify["gtk-cursor-theme-size"]` signals to reapply `set_root_cursor()`.

**Verification:** patch applies cleanly and content is checked. It was compiled in the Ubuntu 26.04 package build on 2026-12-18; runtime not tested. `apply.sh` only applies it with `--experimental`. The original MR is closed; review before sending.

### 2.11 `unity-lens-photos` — #131 / LP #2069962 (libsoup3)

**Failure:** `unity_facebook_daemon.py` and `unity_flickr_daemon.py` use the libsoup2 API (`Soup.SessionAsync`, `SoupGNOME.ProxyResolverGNOME`, `queue_message`, `cancel_message`, `msg.status_code`, `msg.reason_phrase`, `msg.response_body.data`) and the package depends on `gir1.2-soup-2.4`.

**Fix:** patch `patches/unity-lens-photos/0002-Port-from-libsoup2-to-libsoup3.patch`:

- replace `gir1.2-soup-2.4` with `gir1.2-soup-3.0` in `debian/control`;
- request `gi.require_version("Soup", "3.0")` before importing `Soup`;
- use `Soup.Session()` and `send_and_read_async()`/`send_and_read_finish()` with `Gio.Cancellable`; `_cancel_search()` cancels the previous request and ignores old callbacks;
- use `get_status()`, `get_reason_phrase()` and `body.get_data()`;
- remove `SoupGNOME` (libsoup3 already uses the GIO proxy resolver).

**Verification:** patches 0001 and 0002 apply in sequence; Python syntax compiled; the libsoup3 pattern was tested against a local HTTP server in `tests/test_soup3.py` (request with `status`/`reason` and cancellation with `Gio.Cancellable`). The test also confirms that `msg.status_code` does not exist in Python Soup 3 and that `get_status()` is required. The full daemon was not run because the Unity/Online Accounts GI dependencies are missing.

### 2.12 `unity-scope-home` — #131 / LP #2069962 (leftover dependency)

**Failure:** the `ubuntu/devel` branch already contains the Debian patch `drop_smart_scopes_search_and_remove_libsoup.patch`, which removes the Smart Scopes code and the libsoup uses from `configure.ac`/`Makefile.am`. However, `debian/control` still lists `libsoup-gnome2.4-dev` in `Build-Depends`.

**Fix:** patch `patches/unity-scope-home/0001-Remove-leftover-libsoup-build-dependency.patch`, which removes that line.

**Verification:** the existing Debian patch and the new patch apply in sequence; `debian/control`, `configure.ac`, `src/Makefile.am` and `tests/unit/Makefile.am` have no libsoup references. Vala build not run (no `valac`).

**Other packages mentioned in LP #2069962:**

- `unity-china-video-scope`: removed from Resolute (LP #2142619) and not published in Resolute/Stonking. No patch included.
- `unity-scope-video-remote`: not published in the archive since before Noble and the code is Python 2; no patch included.

### 2.13 `unity` — Compiz crash on logout/session end

**Failure:** on Ubuntu 26.04, Compiz crashes with SIGSEGV (Apport report `Signal: 11`) when the Unity shell screen is destroyed: at logout/session end and during `compiz --replace`. The backtrace is:

```text
__pthread_clockjoin_ex (threadid=0, ...)
unity::ThumbnailGenerator::~ThumbnailGenerator()
unity::ThumbnailGeneratorImpl::~ThumbnailGeneratorImpl()
```

`ThumbnailGeneratorImpl::~ThumbnailGeneratorImpl()` calls `pthread_join(thumbnail_thread_, NULL)` unconditionally. If no thumbnail worker was started, `thumbnail_thread_` is 0, and joining thread id 0 crashes. The destructor also ignores `management_thread_`; the constructor does not initialize the management thread fields; and `RunManagement()` clears the wrong flag (`thumbnail_thread_is_running_` instead of `management_thread_is_running_`).

**Fix:** `patches/unity/0004-Fix-ThumbnailGenerator-destructor-crash.patch`:

- initialize `management_thread_is_running_` and `management_thread_` to false and 0;
- join only created threads in the destructor, and join the management thread as well;
- join the previous thumbnail/management thread before creating a new one;
- clear `management_thread_is_running_` in `RunManagement()`, including the error returns.

**Verification:** patch applies; content assertions pass; the Unity package was rebuilt and installed on Ubuntu 26.04 on 2026-12-18. A test under Xvfb with an isolated dconf copy (start `compiz`, then replace it with `compiz --replace`) exited with status 0 and no SIGSEGV after the rebuilt package was installed. The live Unity session must be restarted (log out and in, or reboot) to load the new `libunityshell.so`.

### 2.14 `compiz` — `compiz-config-profile-setter` crash on context free

**Failure:** on Ubuntu 26.04, `/usr/lib/x86_64-linux-gnu/unity/compiz-config-profile-setter` crashes with SIGSEGV in `ccsObjectGetInterface_` when the profile is switched (for example to `unity-lowgfx`). The crash stack is:

```text
ccsObjectGetInterface_
ccsFindPlugin
findSettingAndPluginToUpdateFromPath
updateSettingWithGSettingsKeyName
ccsGSettingsValueChanged
GSettings "changed" signal
g_settings_set_value
writeVariantToKey
writeOption
ccsWriteChangedSettingsDefault
ccsImportFromFileDefault
ccsSetProfileDefault
initGeneralOptions
ccsEmptyContextNew
ccsContextNew
main
```

`ccsFreeContextDefault()` frees the context but never releases `cPrivate->backend`. The GSettings backend and its wrappers stay alive with `"changed"` handlers connected to `ccsGSettingsValueChanged` and a stale `priv->context`. When the second context imports a profile and writes GSettings, the old handler fires and dereferences the freed context. Even after releasing the backend, the dconf backend can keep the GSettings object alive through a pending idle callback, so the handler still fires.

**Fix:** `patches/unity/0005-Use-ccsContextDestroy-in-config-tools.patch` and `patches/compiz/0001-Fix-profile-setter-crash-on-context-free.patch`:

- in `unity`, change the profile setter and the active-plugins safety check from `ccsFreeContext()` to `ccsContextDestroy()`, which releases the backend before freeing the context;
- in `compiz`, disconnect `ccsGSettingsValueChanged` from every wrapper in `settingsList` before freeing the list, both on profile change and on backend detach;
- disconnect `gnomeGSettingsValueChanged` from the GNOME integration wrappers before freeing the factory hash table.

The `ccsFreeContextDefault()` function keeps its API contract of not releasing the backend; the tests use `ccsFreeContext()` with a caller-owned mock backend. The backend is released by `ccsContextDestroy()`, which was already the intended API for this.

**Verification:** both patches apply at the pinned commits; content assertions pass. The crash was reproduced under Xvfb with an isolated read-only dconf directory, and the patched `libcompizconfig`/`libgsettings` libraries completed the profile switch without SIGSEGV. The patched `libcompizconfig0` and `compiz-gnome` packages were built and installed on Ubuntu 26.04 on 2026-12-19; the profile setter exited normally under the same reproduction with the installed system libraries.

## 3. Open issues still without a patch in this repository

### High priority / release blockers

| Issue / Bug | Component | Status and how to resolve |
| --- | --- | --- |
| #131 / LP #2069962 (Critical) | unity-lens-photos, unity-scope-home | Fixed in this repository (2.11 and 2.12): `unity-lens-photos` was ported to libsoup3 and depends on `gir1.2-soup-3.0`; `unity-scope-home` had the leftover `libsoup-gnome2.4-dev` removed. `unity-china-video-scope` was removed from Resolute (LP #2142619); `unity-scope-video-remote` has not been published since before Noble and uses Python 2. |
| #205 (27.04) | indicator-keyboard, unity-settings-daemon, unity-control-center | fcitx4 was removed from Debian and replaced by fcitx5. `indicator-keyboard` has `fcitx-libs-dev`/`gir1.2-fcitx-1.0`; `unity-settings-daemon` uses `--enable-fcitx` and `fcitx-gclient`; `unity-control-center` too. Migrate to fcitx5 or remove support before Tenacious. |
| #206 (27.04) | unity-gtk-module | No reverse dependencies on Stonking. Remove the package (and `unity-gtk-module-autopilot`) from the archive; it is another source repository. |
| #153 (27.04) | overlay-scrollbar / unity-gtk-module / meta package | GTK2 apps break with `undefined reference to symbol ubuntu_gtk_set_use_overlay_scrollbar`. Issue suggestion: remove `overlay-scrollbar`/`overlay-scrollbar-gtk2` from the Recommends of `ubuntu-unity-desktop` (ubuntu-unity-meta, not cloned) or fix the package. |
| #149 / LP #2143760 | unity-settings-daemon | Fixed in this repository (2.7): Resolute branch migrated from CDBS to DebHelper; clean 26.04 build verified. |
| #158 / LP #2146369 (26.04, Regression) | yelp | Yelp crashes because of the AppArmor profile/user namespace restriction (bwrap). The fix belongs to the `yelp` package (Canonical), not to an Ubuntu Unity repository. Workaround: AppArmor profile copied from `signal-desktop` and restart `apparmor.service`. |

### Medium priority / investigation

| Issue | Status |
| --- | --- |
| #213 and #214 | HiDPI on the greeter and Nemo labels at 2x after logging in from a HiDPI greeter. There are closed MRs with a fix: `unity-settings-daemon!1` (automatic scale across all monitors), `unity-settings-daemon!2` (`Type=notify`/`READY=1`) and `unity-session!2` (`nemo-unity.service`). They need review, rebase and testing; not included here. |
| #211 | light-locker does not lock the screen; log shows `org.freedesktop.login1.NoSessionForPID` and `session_id is not set`. Investigate `XDG_SESSION_ID` in the service/autostart (related to #223) and the logind profile. |
| #162, #170, #180 | Cancel/logout/reboot and double confirmation. #222 fixes the `RequestReboot`/`RequestShutdown` methods, but cancel/confirmation logic still needs review in `unity` and the indicators. |
| #171 | "Show my name" does not show the name. It should improve with #223 (session lookup), but it still needs panel validation. |
| #146 | Compiz crash on the 26.04 Live ISO boot; a reproducible Compiz SIGSEGV on logout/`--replace` was found in `unity` and fixed in 2.13. The Live ISO boot crash itself was not reproduced, so confirm whether it has the same backtrace. |
| #161, #165 | Invisible/unresponsive cursor (26.04 regression); investigate Xorg/Compiz/cursor theme; no patch. |
| #120, #121, #189, #190, #192 | Flicker, app crashes, top bar graphics issue, suspend and freeze; runtime symptoms without deterministic reproduction in the analyzed repositories. |
| #185, #168 | Wallpaper changes by itself / default wallpaper is blurry; Ubuntu Unity assets/artwork, outside the cloned packages. |
| #193, #210 | Ambiance/Radiance missing the `gtk-2.0` folder (Unity Tweak Tool cannot find it); theme/Unity Tweak Tool issue, not in the analyzed code. |
| #195 | classicmenu-indicator appears twice and needs a workaround for LP #2018407; package external to Ubuntu Unity. |
| #177 | Emptying the trash from the dash breaks Nemo; Nemo/apport bug, no patch. |
| #186, #130, #183 | Bluetooth: #183 should be fixed by #221; Bluetooth audio and speaker connection need bluez/pipewire logs. |
| #134 | unity-control-center breaks on 24.04 after a gnome-control-center update; out of focus for 26.04/26.10/27.04. |
| #136 | Remove `alsa-base` from the `ubuntu-unity-desktop` dependencies (ubuntu-unity-meta, not cloned). |
| #148, #150, #151, #167, #169, #181, #191, #204, #188 | GTK save dialog, livepatch popup, Dash indexing, native notifications, logout without shell, icon spacing, application lens, redshift; need reproduction and/or a specific package. |
| #173, #198 | Purple Yaru theme / kokedera theme; art/theme repositories (`yaru-theme-unity`, artwork). |
| #182, #176, #155, #129, #127, #126, #128, #135, #143 | Login crash, 24.04 freeze, libgtk-nocsd0, gtk2/globalmenu, XDG file browser, Lomiri gaps, Ayatana indicators, yt-dlp integration; outside the repositories or need specific analysis. |
| #137, #138, #139, #140, #156, #164, #172, #174, #175, #178, #179, #196, #198 | Features/roadmap/requests; not code bugs in the analyzed packages. |

## 4. Recommendations per release

### Resolute 26.04 (LTS)

- Apply the packaging patches #217 (greeter/keyboard), #219, #221 (bluetooth/printers) and the code patches #222, #223, #218 and #212.
- Apply the Resolute `unity-settings-daemon` patch 0003 (#149, CDBS to DebHelper). The clean 26.04 build was verified with `dpkg-checkbuilddeps` and `dpkg-buildpackage` on 2026-12-18.
- Apply the `unity` patch 0004 to fix the Compiz crash on logout/session end.
- Apply the `compiz` patch 0001 to fix the `compiz-config-profile-setter` crash on context free.
- Evaluate the nux #163 backport (`0001-resolute-...`) if the license policy is also required on 26.04; the original release had an exception.
- Apply the `unity-lens-photos` patch 0002 (#131 libsoup3) and the `unity-scope-home` patch (leftover build-dep). Resolve #158 (yelp/AppArmor) for security/stability updates.

### Stonking 26.10

- Apply all patches listed in the matrix, paying attention to `systemd-dev` for `indicator-keyboard` (#221) and to nux #163 (replace the broken ICU patch).
- Remove `unity-autopilot` (#197), fix the Unity CMake FTBFS (#2173682) and apply the `unity` ThumbnailGenerator crash fix (0004).
- Apply the `compiz` profile setter crash fix (0001).
- Apply the #131 patches (`unity-lens-photos` and `unity-scope-home`) and plan #205, #206 and #153 before Tenacious.

### Tenacious 27.04 (T-Rex)

- Apply the `unity-lens-photos` #220 patch (no `libgdata`).
- Keep the #131 patches (`unity-lens-photos` and `unity-scope-home`). Resolve #205 (fcitx4), #206 (unity-gtk-module) and #153 (GTK2/overlay-scrollbar) to avoid breaking packages in the archive.
- Review/merge the HiDPI MRs (#213/#214) and the cursor patch (#212).
- Keep patches #217/#218/#219/#221/#222/#223, the `unity` patches 0004, 0005 and 0006, the `compiz` patch 0001 and nux #163.

## 5. Verification performed and limitations

`./scripts/verify.sh` was executed successfully on 2026-12-19 (`All checks passed (40 ok)`):

- Downloaded all pinned Launchpad commits and verified the hash (including `unity-scope-home`).
- Tested `scripts/apply.sh` on clean copies: stable patches without touching experimental ones, `--experimental` mode, and automatic detection of the Resolute branches of `indicator-keyboard`, `nux` and `unity-settings-daemon`.
- Applied all patches with `git apply --check`/`git apply` (including resolute branches of `indicator-keyboard`, `unity-settings-daemon` and `nux`), keeping the experimental patches (`FindCompiz` and greeter cursor) in a separate section at the end.
- Validated the Resolute `unity-settings-daemon` patch 0003: DebHelper rules, install paths, GCC 15 flags, `debhelper-compat (= 13)`, removed `debian/compat`, removed old build deps, and `debian/not-installed`.
- Validated the `unity` patch 0004 (`ThumbnailGenerator` join guards and thread initialization), patch 0005 (`ccsContextDestroy` in the Compiz config tools) and patch 0006 (local `nux-4.0.pc` with `libpcre2-8`).
- Validated the `compiz` patch 0001 (GSettings signal disconnection; the backend is released by `ccsContextDestroy`).
- Validated Python syntax of `unity/tools/unity.cmake` with `SyntaxWarning` as an error and of the `unity-lens-photos` scripts; ran `tests/test_soup3.py` against a local HTTP server when the Soup 3.0 GIR is installed.
- Validated removal of libsoup2 in `unity-lens-photos` and of the leftover build-dep in `unity-scope-home`, including the existing Debian Smart Scopes patch.
- Compiled `NuxCore/Character/NUni.cpp` with `g++ -std=c++14 -Wall -Wextra -Werror` and ran `tests/test_nuni.cpp` for Stonking/Tenacious and Resolute.
- Validated with assertions the changed content of `debian/control`, Unity methods, indicator-session helpers, the xrandr warning, Picasa/GData removal and removal of the non-free Unicode notices in nux.

On Ubuntu 26.04 Unity (Resolute), on 2026-12-18, 23 patched binary packages were built and installed (including the experimental FindCompiz and greeter cursor patches). On 2026-12-19, the patched `libcompizconfig0` and `compiz-gnome` packages were built and installed to fix the profile setter crash; the profile setter exited normally in the isolated read-only dconf reproduction. `unity-settings-daemon` was also built cleanly with `dpkg-checkbuilddeps` passing and `DEB_BUILD_OPTIONS=nocheck dpkg-buildpackage -us -uc -b` (no `-d`). The `unity` package was rebuilt and installed with patch 0004 for the Compiz crash; a compiz `--replace` test under Xvfb exited cleanly with status 0.

`verify.sh` does not run full package builds or runtime tests. Before upload, each patch should still pass `dpkg-buildpackage`/`pbuilder` on all three series (Resolute, Stonking and Tenacious); only Resolute was built here.

No patch has been submitted to GitLab or package repositories. On 2026-12-19 the patched source packages were uploaded to the Launchpad PPA `ppa:floatingskies/unity-fixups` with the account `floatingskies` and key `5C3D 0CB0 C92E 757A 6995 069B A5C1 4D68 E83B 3E4E`. At the last check, Launchpad had not published the binaries yet (all uploads `Pending` publication).
