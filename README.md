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

- `unity`: #222 (shutdown/reboot methods + Python strings), #197/#184 (remove obsolete `unity-autopilot` package).
- `indicator-bluetooth`, `indicator-printers`: #221 (`systemd-dev` in `Build-Depends`, LP #2153375 and #183).
- `indicator-keyboard`: #221 and #217 (build dependencies for Stonking/Tenacious and for Resolute).
- `indicator-session`: #223 (look up the user session from logind/LightDM for `systemd --user`).
- `unity-greeter`: #217 (lightdm) and #219 (split `network-manager-gnome` dependency).
- `unity-settings-daemon`: #218 (do not abort with SIGABRT when touchscreen mapping fails).
- `unity-lens-photos`: #220 (remove the Picasa scope and the `libgdata` dependency) and #131/libsoup3 port (replace `gir1.2-soup-2.4` with `gir1.2-soup-3.0`, replace `Soup.SessionAsync`/`queue_message` with `Soup.Session`/`send_and_read_async` and `Gio.Cancellable`).
- `unity-scope-home`: #131 (remove the leftover `libsoup-gnome2.4-dev` from `Build-Depends`; the existing Debian patch already removes the code and the other libsoup uses).
- `nux`: #163 (replace the non-free Unicode code with a clean-room implementation; also fixes the existing ICU patch).

Experimental patches (`patches/experimental/`):

- `unity`: LP #2173682 (Tenacious FTBFS due to `FindCompiz.cmake`).
- `unity-greeter`: #212 (greeter cursor, derived from a closed MR).

These two experimental patches have not been compiled or tested at runtime. `apply.sh` only applies them with `--experimental`.

## Release matrix

| Fix | Resolute 26.04 | Stonking 26.10 | Tenacious 27.04 | Notes |
| --- | --- | --- | --- | --- |
| unity #222 | yes | yes | yes | shutdown/reboot methods and Python strings |
| unity #197/#184 | yes | yes | yes | remove obsolete `unity-autopilot` package |
| unity LP #2173682 (experimental) | yes | yes | yes | `0003-FindCompiz` is mainly for the Tenacious FTBFS |
| indicator-bluetooth/printers #221 | yes | yes | yes | systemd `.service` files |
| indicator-keyboard #221 | not applicable | yes | yes | `systemd-dev` only needed from Stonking |
| indicator-keyboard #217 | yes | yes | yes | separate patch for the resolute branch |
| unity-greeter #217/#219 | yes | yes | yes | lightdm build-dep and nm-applet dependency |
| unity-settings-daemon #218 | yes | yes | yes | patch applies to both branches |
| indicator-session #223 | yes | yes | yes | also helps #171 ("Show my name") |
| nux #163 | optional/backport | yes | yes | on 26.10/27.04 the existing patch is replaced |
| unity-lens-photos #220 | not urgent | not urgent | yes | `libgdata` was removed from Debian |
| unity-lens-photos #131 | yes | yes | yes | port to libsoup3 (`gir1.2-soup-3.0`) |
| unity-scope-home #131 | yes | yes | yes | remove leftover libsoup build-dep |
| unity-greeter #212 (experimental) | yes | yes | yes | from a closed MR; review before sending |

## Structure

```text
patches/<package>/*.patch              stable patches against pinned commits
patches/experimental/<package>/*.patch experimental patches, not compiled
docs/audit.md                          detailed audit, open issues and priorities
scripts/verify.sh                      fetches pinned commits, tests apply.sh, applies patches and runs checks
scripts/apply.sh                       applies patches to already downloaded trees
                                          (use --experimental to include experimental patches)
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

## How to verify

```bash
./scripts/verify.sh
```

The script downloads each package at the pinned commit into a temporary directory, tests `scripts/apply.sh` on clean copies (stable patches, `--experimental`, and Resolute branch detection), applies the patches with `git apply --check`/`git apply`, and runs the available checks, including a local libsoup3 test in `tests/test_soup3.py`. Last local run: `All checks passed (32 ok)`.

Limitations: the local environment does not have `valac`, `cmake`, `compiz-dev`, `libwhoopsie-dev` or the generated `indicator-session` D-Bus headers, so full Debian/Ubuntu builds were not run. What was tested is described in `docs/audit.md`.

## How to apply to local trees

```bash
./scripts/apply.sh /path/to/unity /path/to/unity-greeter ...
./scripts/apply.sh --experimental /path/to/unity /path/to/unity-greeter ...
```

Without `--experimental`, patches in `patches/experimental/` are not applied. For `nux`, the patch edits `debian/patches/`; after applying it, also test the internal patch:

```bash
git -C /path/to/nux apply debian/patches/remove_unicode_licensed.patch
```

## Recommended next steps

1. Open MRs/patches in the official bugs (GitLab `ubuntu-unity/issue-tracker` and Launchpad) with patches from this directory.
2. Prioritize the remaining critical blockers: #205 (fcitx4), #206 (unity-gtk-module) and #153 (GTK2 apps). For #131, the packages published in Resolute/Stonking are `unity-lens-photos` and `unity-scope-home`; `unity-china-video-scope` was removed from Resolute (LP #2142619) and `unity-scope-video-remote` has not been published since before Noble.
3. Review and reopen/rebase the closed HiDPI/cursor MRs: `unity-settings-daemon!1`, `!2` and `unity-session!2`.
4. Validate the patches in a chroot/pbuilder for Resolute, Stonking and Tenacious before uploading.
