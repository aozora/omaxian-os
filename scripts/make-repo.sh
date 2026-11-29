#!/bin/bash
# Build the local apt repo ($LOCALREPO) from $OUTDIR/debs with reprepro.
# Same layout as https://apt.omaxian.org (bucket omaxian-apt), so publishing is
# a plain sync of $LOCALREPO/{dists,pool} (scripts/publish-r2.sh).
#
# This script does not sign and does not generate a key. reprepro cannot list
# architecture "all" (it errors), so after includedeb, publish-binary-all.py
# adds main/binary-all/Packages and "all" on the Release Architectures line.
# Sign that Release afterwards with scripts/sign-repo.sh, which reads the
# signing subkey from the local keyring.
. "$(dirname "$0")/lib.sh"
need reprepro python3
mkdir -p "$LOCALREPO/conf"
cat > "$LOCALREPO/conf/distributions" <<EOD
Origin: apt.omaxian.org
Label: Omaxian OS
Suite: $OMAXIAN_APT_SUITE
Codename: $OMAXIAN_APT_SUITE
Architectures: amd64
Components: main
Description: Omaxian OS packages for Devuan $DEVUAN_SUITE
EOD
cat > "$LOCALREPO/conf/options" <<EOD
verbose
ask-passphrase
EOD
sed -i '/ask-passphrase/d' "$LOCALREPO/conf/options"
for deb in "$OUTDIR"/debs/*.deb; do
	# full-ISO-only (needs the upstream voxtype .deb from the offline pool)
	case "${deb##*/}" in omaxian-voxtype_*) continue;; esac
	reprepro -b "$LOCALREPO" includedeb "$OMAXIAN_APT_SUITE" "$deb"
done
python3 "$TOPDIR/scripts/publish-binary-all.py" "$LOCALREPO" "$OMAXIAN_APT_SUITE"
reprepro -b "$LOCALREPO" list "$OMAXIAN_APT_SUITE"
msg "repo indexes ready: $LOCALREPO (unsigned, architecture all published). Sign with scripts/sign-repo.sh"
