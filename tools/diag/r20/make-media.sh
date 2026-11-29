#!/bin/bash
# make-media.sh: build/round20/test-media.iso (label R20TEST) = media/ + pinned.sha256.
# sha256 of every community app's binary inside its verified pinned tarball.
# v1.2.4 pins flowtunes, fantasi and omarchy-local-ai the same way.
set -euo pipefail
TOPDIR=${TOPDIR:-$(cd "$(dirname "$0")/../../.." && pwd)}; SUDO=${SUDO-sudo}  # SUDO= (empty) when /dev/kvm and build/round20 are usable without root
cd "$TOPDIR"
D=build/round20
A=build/src/omaxian/community-apps
DL=build/cache/community-apps/dl
STAGE=build/cache/community-apps/home/.local/bin
mkdir -p $D
T=$(mktemp -d)
cp tools/diag/r20/media/* $T/
: > $T/pinned.sha256
for dir in $A/*/; do
	a=$(basename "$dir")
	[ -f "$dir/install.sh" ] || continue
	if [ -f "$dir/.omaxian-prebuilt" ]; then
		url=$(awk -F= '$1=="url"{sub(/^[^=]*=/,"");print}' "$dir/.omaxian-prebuilt")
		sha=$(awk -F= '$1=="sha256"{print $2}' "$dir/.omaxian-prebuilt")
		bin=$(awk -F= '$1=="bin"{print $2}' "$dir/.omaxian-prebuilt")
		f=$DL/$a--$(basename "$url")
		echo "$sha  $f" | sha256sum -c --quiet
		x=$(mktemp -d)
		tar -xzf "$f" -C "$x"
		echo "$(sha256sum "$x/$bin" | cut -d' ' -f1) $a" >> $T/pinned.sha256
		rm -rf "$x"
	else
		[ -e "$STAGE/$a" ] || { echo "missing staged binary $a" >&2; exit 1; }
		echo "$(sha256sum "$STAGE/$a" | cut -d' ' -f1) $a" >> $T/pinned.sha256
	fi
done
cat $T/pinned.sha256
# signed 0.4.0 repo indexes for the offline apt check (c_v040b)
mkdir -p $T/aptrepo && cp -a build/r20/repo/dists $T/aptrepo/
xorriso -as mkisofs -quiet -V R20TEST -r -J -o $D/test-media.iso $T
rm -rf $T
ls -l $D/test-media.iso
