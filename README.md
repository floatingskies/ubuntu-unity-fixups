# Ubuntu Unity Fixups

Audit and patch set to help the Ubuntu Unity developers fix code, packaging and stability bugs in Ubuntu Unity 7.

## Purpose

This repository is meant to **help** the Ubuntu Unity developers, not to criticize the project or claim that "Ubuntu Unity is bad" or "is being destroyed".

Ubuntu Unity has a small team. This audit and these patches are a guide to existing bugs, packaging problems and next steps. The goal is to give the team a clear direction of what can be worked on, so they can decide what to prioritize.

Please do not use this repository to start arguments or to attack the Ubuntu Unity project. The goal is to make maintenance easier for the people already doing the work.

The patches are suggestions. Nothing here has been submitted to GitLab, Launchpad or package repositories automatically. This project is not affiliated with Canonical or the Ubuntu Unity team.

## Sources

- Official GitLab: <https://gitlab.com/ubuntu-unity> (issue tracker project `18754500`)
- Official source code on Launchpad: `https://git.launchpad.net/ubuntu/+source/<package>`
- Canonical bugs: <https://bugs.launchpad.net/ubuntu>

Audit date: 2026-12-18. The audit reviewed 77 open issues on GitLab and the related Launchpad bugs.

## Repository status

This directory contains local patches and documentation. Nothing has been submitted to the upstream GitLab, Launchpad or package repositories.

Stable patches (`patches/<package>/`):

- `unity`: #222 (shutdown/reboot methods + Python strings), #197/#184 (remove obsolete `unity-autopilot` package), fix the Compiz crash on logout/session end (`ThumbnailGenerator` destructor joining an unstarted thread), and use `ccsContextDestroy` in the Compiz config tools so the backend is released with the context.
- `indicator-bluetooth`, `indicator-printers`: #221 (`systemd-dev` in `Build-Depends`, LP #2153375 and #183).
- `indicator-keyboard`: #221 and #217 (build dependencies for Stonking/Tenacious and for Resolute).
- `indicator-session`: #223 (look up the user session from logind/LightDM for `systemd --user`) and CMake 3.5 minimum (builds with CMake 4.2).
- `unity-greeter`: #217 (lightdm) and #219 (split `network-manager-gnome` dependency).
- `unity-settings-daemon`: #218 (do not abort with SIGABRT when touchscreen mapping fails), GCC 15 callback fix for `g_queue_free_full`, and #149 (Resolute CDBS to DebHelper migration with correct install paths and no unused `libappindicator3-dev` build dependency).
- `unity-lens-photos`: #220 (remove the Picasa scope, its leftover build references, and the `libgdata` dependency) and #131/libsoup3 port (replace `gir1.2-soup-2.4` with `gir1.2-soup-3.0`, replace `Soup.SessionAsync`/`queue_message` with `Soup.Session`/`send_and_read_async` and `Gio.Cancellable`).
- `unity-scope-home`: #131 (remove the leftover `libsoup-gnome2.4-dev` from `Build-Depends`; the existing Debian patch already removes the code and the other libsoup uses, and makes `Config.PKGDATADIR` public).
- `nux`: #163 (replace the non-free Unicode code with a clean-room implementation; also fixes the existing ICU patch). The Resolute patch also changes `Nux/nux.pc.in` from `libpcre` to `libpcre2-8`.
- `compiz`: fix the `compiz-config-profile-setter` SIGSEGV when a context is freed (disconnect the GSettings `changed` handlers before the context is destroyed; the backend is released by `ccsContextDestroy` with the `unity` patch 0005).

Experimental patches (`patches/experimental/`):

- `unity`: LP #2173682 (Tenacious FTBFS due to `FindCompiz.cmake`).
- `unity-greeter`: #212 (greeter cursor, derived from a closed MR).

These two experimental patches were compiled as part of the Ubuntu 26.04 package build on 2026-12-18, but they have not been tested at runtime. `apply.sh` only applies them with `--experimental`.

## Release matrix

| Fix | Resolute 26.04 | Stonking 26.10 | Tenacious 27.04 | Notes |
| --- | --- | --- | --- | --- |
| unity #222 | yes | yes | yes | shutdown/reboot methods and Python strings |
| unity #197/#184 | yes | yes | yes | remove obsolete `unity-autopilot` package |
| unity ThumbnailGenerator crash | yes | yes | yes | guard `pthread_join` in `ThumbnailGenerator` destructor |
| unity profile setter context destroy | yes | yes | yes | use `ccsContextDestroy` in Compiz config tools |
| unity build with archive nux | yes | yes | yes | use a local `nux-4.0.pc` that requires `libpcre2-8` |
| unity LP #2173682 (experimental) | yes | yes | yes | `0003-FindCompiz` is mainly for the Tenacious FTBFS |
| indicator-bluetooth/printers #221 | yes | yes | yes | systemd `.service` files |
| indicator-keyboard #221 | not applicable | yes | yes | `systemd-dev` only needed from Stonking |
| indicator-keyboard #217 | yes | yes | yes | separate patch for the resolute branch |
| unity-greeter #217/#219 | yes | yes | yes | lightdm build-dep and nm-applet dependency |
| unity-settings-daemon #218 | yes | yes | yes | patch applies to both branches |
| unity-settings-daemon GCC 15 callback | yes | yes | yes | fix `g_queue_free_full` callback type |
| unity-settings-daemon #149 | yes (backport) | already fixed | already fixed | migrate Resolute packaging from CDBS to DebHelper |
| indicator-session #223 | yes | yes | yes | also helps #171 ("Show my name") |
| indicator-session CMake 3.5 | yes | yes | yes | compatible with CMake 4.2 |
| nux #163 | optional/backport | yes | yes | on 26.10/27.04 the existing patch is replaced; Resolute also fixes `nux.pc` |
| unity-lens-photos #220 | not urgent | not urgent | yes | `libgdata` was removed from Debian |
| unity-lens-photos #131 | yes | yes | yes | port to libsoup3 (`gir1.2-soup-3.0`) |
| unity-scope-home #131 | yes | yes | yes | remove leftover libsoup build-dep |
| unity-greeter #212 (experimental) | yes | yes | yes | from a closed MR; review before sending |
| compiz profile setter crash | yes | yes | yes | disconnect GSettings handlers on context free |

## Structure

```text
patches/<package>/*.patch              stable patches against pinned commits
patches/experimental/<package>/*.patch experimental patches, not compiled
docs/audit.md                          detailed audit, open issues and priorities
docs/merge-proposals.md                Launchpad merge proposal targets and steps
scripts/verify.sh                      fetches pinned commits, tests apply.sh, applies patches and runs checks
scripts/apply.sh                       applies patches to already downloaded trees
                                          (use --experimental to include experimental patches)
scripts/ppa-prepare.sh                 builds unsigned source packages for a Launchpad PPA
scripts/mp-prepare.sh                  prepares per-package branches for Launchpad merge proposals
tests/test_nuni.cpp                    tests for the nux UTF conversions
tests/test_soup3.py                    local libsoup3 test for unity-lens-photos
```

## Pinned commits

All hashes are from the Launchpad `ubuntu/devel` branch unless noted:

| Package | Commit |
| --- | --- |
| unity | `b786511ab84722c3ede0286f85a95c5e8769a17f` |
| unity-greeter | `025eb0cb150d0fbc5e0466449803baa547d4ebe7` |
| unity-settings-daemon | `a4285410b805a126d6b0eb043e768cb4dae8d6ff` (resolute: `4902530ad071fce5e14573d4ae8a07acc281863c`) |
| indicator-bluetooth | `3540ba215ffbb117d899e24b6fb5192176518e31` |
| indicator-printers | `c5e42e6ad97f95861d59073ba8d7d63edf857bd2` |
| indicator-keyboard | `dc3fd5db0771f5c9bf96478299e6c89b0987f234` (resolute: `134e19512e147c13761fc269417cf542a2c396c9`) |
| indicator-session | `d34d4b2bd8d4e093f1157254090a5b47888db30e` |
| unity-lens-photos | `5fc4583a69c27796cd2eab561caab4e2e2c9f033` |
| unity-scope-home | `fb12d1285d1cd1ea67c54956a8b4bb286ee5abe6` |
| nux | `2c1878a8dae9c63ccc1efb9fad0943d14fe782a6` (resolute: `21899c2d5905b6714e1c85bf32c01dfb55ccb970`) |
| compiz | `d0e41f0410324a31d1a66580b3da9e8d4978103e` |

## How to verify

```bash
./scripts/verify.sh
```

The script downloads each package at the pinned commit into a temporary directory, tests `scripts/apply.sh` on clean copies (stable patches, `--experimental`, and Resolute branch detection), applies the patches with `git apply --check`/`git apply`, and runs the available checks, including a local libsoup3 test in `tests/test_soup3.py`. Last local run: `All checks passed (40 ok)`.

All 23 binary packages for Resolute 26.04 were built and installed on Ubuntu 26.04 Unity on 2026-12-18 with the patches in this repository. The `unity` package was rebuilt with patch 0004 to fix the Compiz crash on logout/session end. On 2026-12-19, the `libcompizconfig0` and `compiz-gnome` packages were rebuilt with the `compiz` patch to fix the `compiz-config-profile-setter` crash. The experimental patches were compiled, but runtime tests were not run. `verify.sh` does not run full package builds or runtime tests. See `docs/audit.md` for the earlier audit and its limitations.

## Launchpad PPA

The Resolute 26.04 packages with the stable fixes are published in the PPA:

<https://launchpad.net/~floatingskies/+archive/ubuntu/unity-fixups>

A PPA cannot accept binary `.deb` uploads. It takes source packages and Launchpad builds the binaries. The PPA contains all 11 source packages with the stable patches. Experimental patches are not included. The first uploads use the `+uu1` suffix. `unity`, `unity-settings-daemon` and `compiz` also have `+uu2` uploads with fixes for the Launchpad build failures. Launchpad built all packages and published the PPA on 2026-12-19; `InRelease` and the package indexes are available.

To prepare the source packages again:

```bash
./scripts/ppa-prepare.sh /var/tmp/uu-ppa
debsign /var/tmp/uu-ppa/source/*.changes
dput ppa:floatingskies/unity-fixups /var/tmp/uu-ppa/source/*.changes
```

The script downloads the Resolute archive sources, applies the stable patches with `scripts/apply.sh`, adds a `+uu1` changelog entry (set `SUFFIX` to change it and `PACKAGES` to select packages) and writes the source packages to `/var/tmp/uu-ppa/source`.

To install from the PPA:

```bash
sudo add-apt-repository ppa:floatingskies/unity-fixups
sudo apt-get update
sudo apt-get install unity unity-greeter unity-settings-daemon \
  indicator-bluetooth indicator-printers indicator-keyboard indicator-session \
  unity-lens-photos unity-scope-home nux-tools compiz-gnome libcompizconfig0
```

Only Resolute 26.04 was built and tested. The PPA source packages are signed with the key `5C3D 0CB0 C92E 757A 6995 069B A5C1 4D68 E83B 3E4E` (`Ariel Closs Novais <arielcloss@gmail.com>`).

## Merge proposals for Ubuntu Unity

`docs/merge-proposals.md` lists the Launchpad target repositories
(`lp:ubuntu/+source/<package>`, branch `ubuntu/resolute`) and the steps to
propose the stable Resolute fixes for the Ubuntu Unity team.

To create the local branches with one commit per fix and a `debian/changelog`
entry with the next Ubuntu revision:

```bash
./scripts/mp-prepare.sh /var/tmp/ubuntu-unity-mp
```

The script prepares all 11 packages, writes the branch `fixups/resolute` to
`/var/tmp/ubuntu-unity-mp/work/<package>` and exports the commits as patches in
`/var/tmp/ubuntu-unity-mp/patches/<package>/`. It does not push anything. The
experimental patches are not included.

## How to apply to local trees

```bash
./scripts/apply.sh /path/to/unity /path/to/unity-greeter ...
./scripts/apply.sh --experimental /path/to/unity /path/to/unity-greeter ...
```

The script detects the Resolute branches of `nux`, `indicator-keyboard` and `unity-settings-daemon`. For `unity-settings-daemon`, patch `0003` applies only when `debian/rules` still includes CDBS. Without `--experimental`, patches in `patches/experimental/` are not applied.

For `unity-scope-home`, push its existing Debian patches after `apply.sh`:

```bash
cd /path/to/unity-scope-home
QUILT_PATCHES=debian/patches quilt push -a
```

For `nux`, the patch edits `debian/patches/`; after applying it, also test the internal patch:

```bash
git -C /path/to/nux apply debian/patches/remove_unicode_licensed.patch
```

## Build and install on Ubuntu 26.04 Unity

These steps build the patched packages on Ubuntu 26.04 (Resolute) Unity. This is the procedure used on 2026-12-18.

### 1. Install build dependencies

```bash
sudo apt-get update
sudo apt-get install -y \
  build-essential git ca-certificates pkg-config \
  appmenu-gtk3 at-spi2-core autotools-dev cmake cmake-extras compiz-dev \
  dbus dbus-test-runner dbus-x11 debhelper debhelper-compat dh-autoreconf \
  dh-python dh-sequence-translations dh-translations doxygen fcitx-libs-dev \
  fonts-ubuntu gcovr gir1.2-fcitx-1.0 gir1.2-glib-2.0 gir1.2-gtk-3.0 \
  gnome-common google-mock googletest gperf gsettings-desktop-schemas-dev \
  gsettings-ubuntu-schemas gsettings-unity-schemas-dev gtk-doc-tools \
  humanity-icon-theme hwdata intltool lcov libaccountsservice-dev \
  libappstream-glib-dev libasound2-dev libatk1.0-dev libbamf3-dev \
  libboost-dev libboost-filesystem-dev libboost-system-dev libcairo2-dev \
  libcanberra-dev libcanberra-gtk3-dev libcolord-dev libcompizconfig0-dev \
  libcups2-dev libdbus-1-dev libdbus-glib-1-dev libdbusmenu-glib-dev \
  libdbusmenu-gtk3-dev libdee-dev libegl1-mesa-dev libfontconfig1-dev \
  libgdk-pixbuf-2.0-dev libgee-0.8-dev libgeis-dev libgirepository1.0-dev \
  libgl1-mesa-dev libgl1-mesa-dri libgles2-mesa-dev libglewmx-dev \
  libglib2.0-dev libglu1-mesa-dev libgnome-desktop-3-dev libgnomekbd-dev \
  libgtest-dev libgtk-3-dev libgudev-1.0-dev libibus-1.0-dev libido3-0.1-dev \
  libindicator-dev libindicator3-dev libjson-glib-dev libjson-perl \
  liblcms2-dev liblightdm-gobject-dev libnm-dev libnotify-dev libnss3-dev \
  libpam0g-dev libpango1.0-dev libpci-dev libpcre2-dev libpixman-1-dev \
  libpng-dev libpolkit-gobject-1-dev libpulse-dev librsvg2-dev \
  libsigc++-2.0-dev libstartup-notification0-dev libsystemd-dev libunity-dev \
  libunity-misc-dev libunity-settings-daemon-dev libupower-glib-dev \
  libwacom-dev libwhoopsie-dev libx11-dev libxcb-icccm4-dev libxcomposite-dev \
  libxdamage-dev libxext-dev libxfixes-dev libxi-dev libxinerama-dev \
  libxkbfile-dev libxklavier-dev libxpathselect-dev libxt-dev libxtst-dev \
  libxxf86vm-dev libzeitgeist-2.0-dev lightdm-vala lsb-release \
  python-is-python3 python3 python3-all python3-dev python3-distutils-extra \
  python3-gi python3-setuptools quilt systemd systemd-dev \
  unity-settings-daemon-dev unity-settings-daemon-schemas uuid-dev valac \
  valgrind xauth xkb-data xorg xserver-xorg-input-wacom \
  xserver-xorg-video-dummy xsltproc xvfb yaru-theme-icon
```

Do not install `libappindicator3-dev` on 26.04. It conflicts with the Ayatana appindicator packages, and the patched `unity-settings-daemon` does not use it. The Resolute `0003` patch removes that build dependency.

### 2. Fetch the pinned Resolute source trees

```bash
LP="https://git.launchpad.net/ubuntu/+source"
fetch() {
  git init "$1"
  git -C "$1" remote add origin "$LP/$1"
  git -C "$1" fetch --depth 1 origin "$2"
  git -C "$1" checkout FETCH_HEAD
}
mkdir -p ~/uu-build && cd ~/uu-build
fetch unity b786511ab84722c3ede0286f85a95c5e8769a17f
fetch unity-greeter 025eb0cb150d0fbc5e0466449803baa547d4ebe7
fetch unity-settings-daemon 4902530ad071fce5e14573d4ae8a07acc281863c
fetch indicator-bluetooth 3540ba215ffbb117d899e24b6fb5192176518e31
fetch indicator-printers c5e42e6ad97f95861d59073ba8d7d63edf857bd2
fetch indicator-keyboard 134e19512e147c13761fc269417cf542a2c396c9
fetch indicator-session d34d4b2bd8d4e093f1157254090a5b47888db30e
fetch unity-lens-photos 5fc4583a69c27796cd2eab561caab4e2e2c9f033
fetch unity-scope-home fb12d1285d1cd1ea67c54956a8b4bb286ee5abe6
fetch nux 21899c2d5905b6714e1c85bf32c01dfb55ccb970
fetch compiz d0e41f0410324a31d1a66580b3da9e8d4978103e
```

### 3. Apply the patches

```bash
cd /path/to/ubuntu-unity-fixups
./scripts/apply.sh --experimental ~/uu-build
cd ~/uu-build/unity-scope-home
QUILT_PATCHES=debian/patches quilt push -a
cd ..
```

Use `--experimental` to include the `unity` FindCompiz and `unity-greeter` cursor patches. Omit it if you want only stable patches. For `unity-settings-daemon`, `apply.sh` applies the Resolute DebHelper migration patch only when `debian/rules` uses CDBS.

### 4. Build the packages

Build `nux` and `unity-settings-daemon` first, then install their new development packages before building `unity`:

```bash
cd ~/uu-build/nux
DEB_BUILD_OPTIONS=nocheck dpkg-buildpackage -us -uc -b -j"$(nproc)"
sudo dpkg -i ../libnux-4.0-*.deb ../nux-tools_*.deb

cd ~/uu-build/unity-settings-daemon
DEB_BUILD_OPTIONS=nocheck dpkg-buildpackage -us -uc -b -j"$(nproc)"
sudo dpkg -i ../libunity-settings-daemon*.deb ../unity-settings-daemon*.deb

for p in unity unity-greeter indicator-bluetooth indicator-printers indicator-keyboard indicator-session unity-lens-photos compiz; do
  (cd ~/uu-build/$p && DEB_BUILD_OPTIONS=nocheck dpkg-buildpackage -us -uc -b -j"$(nproc)") || exit 1
done

cd ~/uu-build/unity-scope-home
DEB_BUILD_OPTIONS=nocheck dpkg-buildpackage -us -uc -b -nc -j"$(nproc)"
```

`unity-scope-home` uses `-nc` because its Debian patches were pushed with `quilt` in step 3.

### 5. Install the packages

```bash
sudo apt-get install -y --no-install-recommends gir1.2-accounts-1.0 gir1.2-signon-2.0
sudo dpkg -i ~/uu-build/*.deb
dpkg --audit
pkg-config --print-requires nux-4.0
```

`pkg-config --print-requires nux-4.0` must list `libpcre2-8`. Log out and log in again, or reboot, to use the rebuilt Unity, greeter, settings daemon and indicators. Run `./scripts/verify.sh` to check the patches without building packages.

## Recommended next steps

1. Open MRs/patches in the official bugs (GitLab `ubuntu-unity/issue-tracker` and Launchpad) with patches from this directory.
2. Prioritize the remaining critical blockers: #205 (fcitx4), #206 (unity-gtk-module) and #153 (GTK2 apps). For #131, the packages published in Resolute/Stonking are `unity-lens-photos` and `unity-scope-home`; `unity-china-video-scope` was removed from Resolute (LP #2142619) and `unity-scope-video-remote` has not been published since before Noble.
3. Review and reopen/rebase the closed HiDPI/cursor MRs: `unity-settings-daemon!1`, `!2` and `unity-session!2`.
4. Validate the patches in a chroot/pbuilder for Resolute, Stonking and Tenacious before uploading.
