#!/usr/bin/env bash
# Build source packages for a Launchpad PPA from the Resolute archive sources.
# Applies the stable fixups patches (scripts/apply.sh, without --experimental),
# bumps each package to <version>+${SUFFIX:-uu1} and creates unsigned source packages.
# Usage: scripts/ppa-prepare.sh [output-dir]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="${1:-/var/tmp/uu-ppa}"
SERIES="${SERIES:-resolute}"
SUFFIX="${SUFFIX:-uu1}"
PACKAGES="${PACKAGES:-all}"
LP="https://launchpad.net/ubuntu/+archive/primary/+sourcefiles"
WORK="$OUT/work"
RESULT="$OUT/source"

REPOS=(unity unity-greeter unity-settings-daemon indicator-bluetooth indicator-printers indicator-keyboard indicator-session unity-lens-photos unity-scope-home nux compiz)

export DEBFULLNAME="${DEBFULLNAME:-Ariel Closs Novais}"
export DEBEMAIL="${DEBEMAIL:-arielcloss@gmail.com}"

log() { printf '\n== %s\n' "$*"; }
fail() { echo "FAIL: $*" >&2; exit 1; }

rm -rf "$WORK" "$RESULT"
mkdir -p "$WORK/archive" "$WORK/tree" "$RESULT"

log "Using archive source versions for $SERIES"
# Ubuntu Unity source versions that match the pinned commits in README.md.
cat > "$OUT/source-versions.txt" <<'EOF'
unity=7.7.1+26.04.20260306-0ubuntu3
unity-greeter=25.04.1-0ubuntu1
unity-settings-daemon=15.04.1+21.10.20220802-0ubuntu6
indicator-bluetooth=0.0.6+17.10.20170605-0ubuntu7
indicator-printers=0.1.7+17.10.20171101-0ubuntu8
indicator-keyboard=0.0.0+19.10.20240924-0ubuntu1
indicator-session=17.3.20+21.10.20210613.1-0ubuntu5
unity-lens-photos=1.0+17.10.20170605-0ubuntu10
unity-scope-home=6.8.2+19.04.20190412-0ubuntu8
nux=4.0.8+18.10.20180623-0ubuntu12
compiz=1:0.9.14.2+25.10.20250930-0ubuntu3
EOF
if [[ "$PACKAGES" != "all" ]]; then
  filter="$(printf '%s\n' $PACKAGES | paste -sd'|' -)"
  grep -E "^($filter)=" "$OUT/source-versions.txt" > "$OUT/source-versions.tmp"
  mv "$OUT/source-versions.tmp" "$OUT/source-versions.txt"
fi
cat "$OUT/source-versions.txt"

log "Fetching .dsc and source files"
while IFS='=' read -r pkg version; do
  dir="$WORK/archive/$pkg"
  mkdir -p "$dir"
  base="${version#*:}"
  dsc="${pkg}_${base}.dsc"
  curl -fsSL -o "$dir/$dsc" "$LP/$pkg/$version/$dsc"
  python3 - "$dir/$dsc" "$dir" "$LP/$pkg/$version" <<'PY'
import hashlib, os, re, subprocess, sys
dsc, outdir, baseurl = sys.argv[1:4]
data = open(dsc, encoding='utf-8').read()
files = {}
section = None
for line in data.splitlines():
    if line in ("Files:", "Checksums-Sha256:"):
        section = line
        continue
    if line and not line.startswith(" "):
        section = None
    if section == "Files:" and line.startswith(" "):
        parts = line.split()
        if len(parts) == 3:
            files[parts[2]] = None
    elif section == "Checksums-Sha256:" and line.startswith(" "):
        parts = line.split()
        if len(parts) == 3 and parts[2] in files:
            files[parts[2]] = parts[1]
for name, sha in files.items():
    path = os.path.join(outdir, name)
    if not os.path.exists(path):
        subprocess.run(["curl", "-fsSL", "-o", path, f"{baseurl}/{name}"], check=True)
    if sha:
        h = hashlib.sha256(open(path, 'rb').read()).hexdigest()
        if h != sha:
            sys.exit(f"sha256 mismatch for {name}")
PY
done < "$OUT/source-versions.txt"
echo "archive sources downloaded"

log "Extracting sources"
while IFS='=' read -r pkg version; do
  base="${version#*:}"
  dsc="$WORK/archive/$pkg/${pkg}_${base}.dsc"
  (cd "$WORK/archive/$pkg" && dpkg-source --skip-patches -x "$dsc" >/dev/null 2>&1)
  extracted="$(find "$WORK/archive/$pkg" -maxdepth 1 -mindepth 1 -type d | head -1)"
  mv "$extracted" "$WORK/tree/$pkg"
  git -C "$WORK/tree/$pkg" init -q
  git -C "$WORK/tree/$pkg" add -A
  git -C "$WORK/tree/$pkg" -c user.name=fixups -c user.email=fixups@localhost commit -qm "archive source"
done < "$OUT/source-versions.txt"

log "Copying upstream tarballs for source builds"
for d in "$WORK/archive"/*; do
  cp -f "$d"/*.orig.tar.* "$d"/*.orig.tar.*.asc "$WORK/tree/" 2>/dev/null || true
  cp -f "$d"/*.orig.tar.* "$WORK/tree/" 2>/dev/null || true
done

log "Applying stable fixups patches"
"$ROOT/scripts/apply.sh" "$WORK/tree"

log "Bumping versions and building source packages"
while IFS='=' read -r pkg version; do
  dir="$WORK/tree/$pkg"
  rm -rf "$dir/.git"
  orig="$(dpkg-parsechangelog -l "$dir/debian/changelog" -S Version)"
  new="${orig}+${SUFFIX}"
  (cd "$dir" && dch --newversion "$new" --distribution "$SERIES" --force-distribution \
    "Rebuild with Ubuntu Unity fixups patches." >/dev/null)
  (cd "$dir" && dpkg-buildpackage -S -us -uc -d >/dev/null)
  cp "$WORK/tree/${pkg}_"*.dsc "$RESULT/"
  cp "$WORK/tree/${pkg}_"*.changes "$RESULT/"
  cp "$WORK/tree/${pkg}_"*_source.buildinfo "$RESULT/" 2>/dev/null || true
  cp "$WORK/tree/${pkg}_"*.tar.* "$RESULT/" 2>/dev/null || true
  cp "$WORK/tree/${pkg}_"*.diff.gz "$RESULT/" 2>/dev/null || true
  echo "built source $pkg $new"
done < "$OUT/source-versions.txt"

log "Source packages in $RESULT"
ls -la "$RESULT"
cat <<EOF

Next steps (require your Launchpad account, GPG key and SSH key):
  1. Create a PPA: https://launchpad.net/~floatingskies/+create-ppa
     (or use the Launchpad web UI with your account).
  2. Register your GPG key and SSH key in your Launchpad profile.
  3. Sign the .changes files:
       debsign $RESULT/*.changes
  4. Upload to the PPA:
       dput ppa:floatingskies/<ppa-name> $RESULT/*.changes
EOF
