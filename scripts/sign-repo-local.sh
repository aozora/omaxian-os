#!/bin/bash
# Sign $LOCALREPO with a THROWAWAY key, to build an ISO on a machine without
# the archive signing subkey. Never for publishing: publish-r2.sh refuses this
# key, and scripts/sign-repo.sh replaces the signature with the real one.
#
# The build trusts $LOCALREPO/omaxian-archive-keyring.pgp only while it runs
# (build-rootfs.sh, s_finalize deletes it). The image keeps the keyring in
# keys/public, which this script does not touch. The key lives in
# $BUILDDIR/test-gnupg.
. "$(dirname "$0")/lib.sh"
need gpg gpgv python3
dist="$LOCALREPO/dists/$OMAXIAN_APT_SUITE"
[ -f "$dist/Release" ] || die "no repo at $LOCALREPO (run scripts/make-repo.sh first)"
export GNUPGHOME="$BUILDDIR/test-gnupg"
mkdir -p "$GNUPGHOME"; chmod 700 "$GNUPGHOME"
UID_TEST="Omaxian OS TEST archive key (DO NOT TRUST) <test@omaxian.invalid>"
if ! gpg --batch --list-secret-keys "=$UID_TEST" >/dev/null 2>&1; then
	msg "generating throwaway test key (no passphrase, expires 1y)"
	gpg --batch --quiet --pinentry-mode loopback --passphrase '' --quick-gen-key "$UID_TEST" ed25519 sign 1y
fi
python3 "$TOPDIR/scripts/publish-binary-all.py" "$LOCALREPO" "$OMAXIAN_APT_SUITE"
gpg --batch --yes --local-user "=$UID_TEST" --clearsign --output "$dist/InRelease" "$dist/Release"
gpg --batch --yes --local-user "=$UID_TEST" --detach-sign --output "$dist/Release.gpg" "$dist/Release"
gpg --batch --yes --export "=$UID_TEST" > "$LOCALREPO/omaxian-archive-keyring.pgp"
gpgv --keyring "$LOCALREPO/omaxian-archive-keyring.pgp" "$dist/InRelease" 2>/dev/null || die "signature check failed"
msg "TEST signature on $LOCALREPO (build only, do not publish)"
