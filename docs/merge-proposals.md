# Launchpad merge proposals for Ubuntu Unity packages

This document prepares the stable Resolute 26.04 fixes for future Launchpad
merge proposals against the Ubuntu Unity package repositories. The patches are
not submitted automatically.

## Target repositories

The official source code and packaging for each package is on Launchpad:

- Target repository: `lp:ubuntu/+source/<package>`
- Target branch: `ubuntu/resolute`
- Reviewer team: `ubuntu-unity-devs` (<https://launchpad.net/~ubuntu-unity-devs>)

All patches are based on the Resolute commits listed in `README.md`. The
experimental patches in `patches/experimental/` are not included in these
branches.

## Prepare the branches

```bash
./scripts/mp-prepare.sh /var/tmp/ubuntu-unity-mp
```

For each package the script:

1. fetches the pinned `ubuntu/resolute` commit from
   `https://git.launchpad.net/ubuntu/+source/<package>`;
2. applies the stable patches from `patches/<package>/`, with one git commit
   per patch (or the Resolute branch patch where a package has branch-specific
   patches);
3. adds a `debian/changelog` entry with the next Ubuntu revision and the
   `resolute` distribution;
4. creates the local branch `fixups/resolute` and exports the commits as
   patches in `/var/tmp/ubuntu-unity-mp/patches/<package>/`.

The script writes the patched trees to `/var/tmp/ubuntu-unity-mp/work/<package>`
and a version table to `/var/tmp/ubuntu-unity-mp/versions.tsv`.

## Packages and prepared versions

| Package | Current version | Prepared version | Fixes included |
| --- | --- | --- | --- |
| `unity` | `7.7.1+26.04.20260306-0ubuntu3` | `7.7.1+26.04.20260306-0ubuntu4` | #222, #197/#184, ThumbnailGenerator crash, `ccsContextDestroy`, local nux pkg-config |
| `unity-greeter` | `25.04.1-0ubuntu1` | `25.04.1-0ubuntu2` | #217, #219 |
| `unity-settings-daemon` | `15.04.1+21.10.20220802-0ubuntu6` | `15.04.1+21.10.20220802-0ubuntu7` | #218, GCC 15 callback, #149 (Resolute Debian packaging) |
| `indicator-bluetooth` | `0.0.6+17.10.20170605-0ubuntu7` | `0.0.6+17.10.20170605-0ubuntu8` | #221 |
| `indicator-printers` | `0.1.7+17.10.20171101-0ubuntu8` | `0.1.7+17.10.20171101-0ubuntu9` | #221 |
| `indicator-keyboard` | `0.0.0+19.10.20240924-0ubuntu1` | `0.0.0+19.10.20240924-0ubuntu2` | #217 (Resolute lightdm build dependency) |
| `indicator-session` | `17.3.20+21.10.20210613.1-0ubuntu5` | `17.3.20+21.10.20210613.1-0ubuntu6` | #223, CMake 3.5 minimum |
| `unity-lens-photos` | `1.0+17.10.20170605-0ubuntu10` | `1.0+17.10.20170605-0ubuntu11` | #220 Picasa/libgdata removal, #131 libsoup3 |
| `unity-scope-home` | `6.8.2+19.04.20190412-0ubuntu8` | `6.8.2+19.04.20190412-0ubuntu9` | #131 leftover libsoup build dependency |
| `nux` | `4.0.8+18.10.20180623-0ubuntu12` | `4.0.8+18.10.20180623-0ubuntu13` | #163 clean-room Unicode, `nux.pc` libpcre2 |
| `compiz` | `1:0.9.14.2+25.10.20250930-0ubuntu3` | `1:0.9.14.2+25.10.20250930-0ubuntu4` | profile setter crash on context free |

The packaging changes are committed directly for native and `1.0` source
packages. For `nux` and `unity-scope-home`, the existing Debian patch
machinery (`debian/patches/` and `dh --with quilt`) is kept and updated.

## Publish branches on Launchpad

The prepared branch is local. To make it available on Launchpad, push it to a
personal fork of the source package:

```bash
pkg=unity   # repeat for each package
work=/var/tmp/ubuntu-unity-mp/work/$pkg
git -C "$work" remote add fork \
  "git+ssh://floatingskies@git.launchpad.net/~floatingskies/ubuntu/+source/$pkg"
git -C "$work" push fork fixups/resolute
```

Replace `floatingskies` with your Launchpad ID if needed. The Launchpad
account must have a registered SSH key whose private key is available to git.

After the push, open the "Propose for merging" page for the new branch and set:

- Source: `lp:~floatingskies/ubuntu/+source/<package>` branch `fixups/resolute`
- Target: `lp:ubuntu/+source/<package>` branch `ubuntu/resolute`
- Reviewer: `ubuntu-unity-devs`
- Description: list the fixes included in the table above and reference the
  Launchpad bugs (`LP: #...`) and GitLab issues (`#...`).

The Launchpad merge proposal page is at:

```text
https://code.launchpad.net/~floatingskies/ubuntu/+source/<package>/+git/<package>/+ref/fixups/resolute/+register-merge
```

## Merge proposal drafts

Use these titles and descriptions when you open the merge proposals.

### `unity`

**Title**

```text
unity: Fix shutdown, ThumbnailGenerator crash, and Resolute build issues
```

**Description**

```text
This merge proposal updates unity on ubuntu/resolute to 7.7.1+26.04.20260306-0ubuntu4.

Changes:
- Fix the shutdown and reboot methods (RequestReboot/RequestShutdown) and Python escape warnings. (GitLab #222)
- Remove the obsolete unity-autopilot package. (GitLab #197, #184)
- Fix the ThumbnailGenerator destructor crash when the shell screen is destroyed. Join only created threads and initialize the management thread fields.
- Use ccsContextDestroy() in the Compiz config tools so the backend is released with the context.
- Use libpcre2 in the local nux pkg-config file during the build.

The experimental FindCompiz patch is not included.

Checks:
The patches were checked locally with scripts/verify.sh and scripts/mp-prepare.sh. The same stable patches were built and published in ppa:floatingskies/unity-fixups for Resolute. Full package builds of this branch were not run.
```

### `unity-greeter`

**Title**

```text
unity-greeter: Fix Resolute build dependencies and network-manager recommends
```

**Description**

```text
This merge proposal updates unity-greeter on ubuntu/resolute to 25.04.1-0ubuntu2.

Changes:
- Build-depend on liblightdm-gobject-dev and lightdm-vala instead of liblightdm-gobject-1-dev. (GitLab #217, LP: #2170310)
- Replace Recommends: network-manager-gnome with network-manager-applet and nm-connection-editor. (GitLab #219)

The experimental cursor patch is not included.

Checks:
The patches were checked locally with scripts/verify.sh and scripts/mp-prepare.sh. The same stable patches were built and published in ppa:floatingskies/unity-fixups for Resolute. Full package builds of this branch were not run.
```

### `unity-settings-daemon`

**Title**

```text
unity-settings-daemon: Fix touchscreen abort, GCC 15 callback, and Resolute packaging
```

**Description**

```text
This merge proposal updates unity-settings-daemon on ubuntu/resolute to 15.04.1+21.10.20220802-0ubuntu7.

Changes:
- Do not abort on touchscreen mapping failure. Warn and clear the GError instead. (GitLab #218, LP: #2178576)
- Fix the g_queue_free_full() callback signature for GCC 15.
- Migrate the Resolute packaging from CDBS to DebHelper. Correct the install paths and remove the unused libappindicator3-dev build dependency. (GitLab #149, LP: #2143760)

Checks:
The patches were checked locally with scripts/verify.sh and scripts/mp-prepare.sh. The same stable patches were built and published in ppa:floatingskies/unity-fixups for Resolute. Full package builds of this branch were not run.
```

### `indicator-bluetooth`

**Title**

```text
indicator-bluetooth: Add systemd-dev to Build-Depends
```

**Description**

```text
This merge proposal updates indicator-bluetooth on ubuntu/resolute to 0.0.6+17.10.20170605-0ubuntu8.

Changes:
- Add systemd-dev to Build-Depends so the build generates the systemd user service. (GitLab #221, GitLab #183, LP: #2153375)

Checks:
The patch was checked locally with scripts/verify.sh and scripts/mp-prepare.sh. The same stable patch was built and published in ppa:floatingskies/unity-fixups for Resolute. Full package builds of this branch were not run.
```

### `indicator-printers`

**Title**

```text
indicator-printers: Add systemd-dev to Build-Depends
```

**Description**

```text
This merge proposal updates indicator-printers on ubuntu/resolute to 0.1.7+17.10.20171101-0ubuntu9.

Changes:
- Add systemd-dev to Build-Depends so the build generates the systemd user service. (GitLab #221, LP: #2153375)

Checks:
The patch was checked locally with scripts/verify.sh and scripts/mp-prepare.sh. The same stable patch was built and published in ppa:floatingskies/unity-fixups for Resolute. Full package builds of this branch were not run.
```

### `indicator-keyboard`

**Title**

```text
indicator-keyboard: Fix lightdm build dependencies on Resolute
```

**Description**

```text
This merge proposal updates indicator-keyboard on ubuntu/resolute to 0.0.0+19.10.20240924-0ubuntu2.

Changes:
- Build-depend on liblightdm-gobject-dev and lightdm-vala instead of liblightdm-gobject-1-dev. (GitLab #217, LP: #2170310)

Checks:
The patch was checked locally with scripts/verify.sh and scripts/mp-prepare.sh. The same stable patch was built and published in ppa:floatingskies/unity-fixups for Resolute. Full package builds of this branch were not run.
```

### `indicator-session`

**Title**

```text
indicator-session: Look up the display session from logind and LightDM
```

**Description**

```text
This merge proposal updates indicator-session on ubuntu/resolute to 17.3.20+21.10.20210613.1-0ubuntu6.

Changes:
- Look up the display session from logind and LightDM for systemd --user. (GitLab #223)
- Require CMake 3.5, which is compatible with CMake 4.2.

Checks:
The patches were checked locally with scripts/verify.sh and scripts/mp-prepare.sh. The same stable patches were built and published in ppa:floatingskies/unity-fixups for Resolute. Full package builds of this branch were not run.
```

### `unity-lens-photos`

**Title**

```text
unity-lens-photos: Drop Picasa scope and port to libsoup3 on Resolute
```

**Description**

```text
This merge proposal updates unity-lens-photos on ubuntu/resolute to 1.0+17.10.20170605-0ubuntu11.

Changes:
- Drop the obsolete Picasa scope and the libgdata dependency. Remove the related build and translation references. (GitLab #220, LP: #2134366)
- Port the Flickr and Facebook scopes from libsoup2 to libsoup3. Use gir1.2-soup-3.0 instead of gir1.2-soup-2.4, and use Soup.Session with send_and_read_async and Gio.Cancellable instead of Soup.SessionAsync and queue_message. (GitLab #131, LP: #2069962)

Checks:
The patches were checked locally with scripts/verify.sh and scripts/mp-prepare.sh. The same stable patches were built and published in ppa:floatingskies/unity-fixups for Resolute. Full package builds of this branch were not run.
```

### `unity-scope-home`

**Title**

```text
unity-scope-home: Remove leftover libsoup build dependency
```

**Description**

```text
This merge proposal updates unity-scope-home on ubuntu/resolute to 6.8.2+19.04.20190412-0ubuntu9.

Changes:
- Remove the leftover libsoup-gnome2.4-dev build dependency from debian/control. (GitLab #131, LP: #2069962)
- Keep the existing Debian patch series. It already removes the libsoup code and makes Config.PKGDATADIR public.

Checks:
The patch and existing quilt patch series were checked locally with scripts/verify.sh and scripts/mp-prepare.sh. The same stable patch was built and published in ppa:floatingskies/unity-fixups for Resolute. Full package builds of this branch were not run.
```

### `nux`

**Title**

```text
nux: Add clean-room Unicode conversions and use libpcre2 in nux.pc
```

**Description**

```text
This merge proposal updates nux on ubuntu/resolute to 4.0.8+18.10.20180623-0ubuntu13.

Changes:
- Update debian/patches/remove_unicode_licensed.patch to replace the non-free Unicode conversions with clean-room LGPL code. This also fixes the existing ICU patch. (GitLab #163, LP: #2147049)
- Update debian/patches/migrate-to-libpcre2.patch so Nux/nux.pc.in requires libpcre2-8 instead of libpcre.
- Add remove_unicode_licensed.patch to debian/patches/series and keep the existing quilt and dh patch machinery.

These changes are specific to the Resolute branch. Newer branches already have these fixes.

Checks:
The patches were checked locally with scripts/verify.sh and scripts/mp-prepare.sh. The internal remove_unicode_licensed.patch applies to the branch, and the NUni.cpp tests compile and pass. The same stable patches were built and published in ppa:floatingskies/unity-fixups for Resolute. Full package builds of this branch were not run.
```

### `compiz`

**Title**

```text
compiz: Fix profile setter crash on context free
```

**Description**

```text
This merge proposal updates compiz on ubuntu/resolute to 1:0.9.14.2+25.10.20250930-0ubuntu4.

Changes:
- Disconnect the GSettings change handlers before the context is freed, so compiz-config-profile-setter does not crash when the profile changes.
- Pair this change with the unity merge proposal that uses ccsContextDestroy() to release the backend with the context.

Checks:
The patch was checked locally with scripts/verify.sh and scripts/mp-prepare.sh. The same stable patch was built and published in ppa:floatingskies/unity-fixups for Resolute. Full package builds of this branch were not run.
```

## Checks before proposing

```bash
./scripts/verify.sh
./scripts/mp-prepare.sh /var/tmp/ubuntu-unity-mp
```

Check that each prepared branch applies the intended patches, has a clean
working tree, and has the expected changelog version. Full package builds for
the merge proposal branches still need to run on Resolute (and on Stonking and
Tenacious when those branches are prepared).
