#!/bin/bash
# Sign $LOCALREPO with the archive subkey that is already in the local GnuPG
# keyring. This is the only signing step for a publishable repo.
#
#   scripts/sign-repo.sh                 sign dists/$OMAXIAN_APT_SUITE/Release
#   scripts/sign-repo.sh --export-public write keys/public from that key
#
# The key is not read from the environment and not generated here. The
# default fingerprint is the published signing subkey
# 5CD4C2DB72E18C42DB59FD87F899ACD0AF4C4E75. Override the lookup with
# OMAXIAN_SIGN_KEY (tests). GNUPGHOME selects the keyring; the default is
# the caller's ~/.gnupg, not the throwaway keys/private/gnupg tree.
#
# Refuses a key whose uid says "DO NOT TRUST". Publishing binary-all (if
# the index is not there yet) happens before the signature, so InRelease
# covers it. reprepro export is not used to sign: it would rebuild Release
# and drop architecture all.
. "$(dirname "$0")/lib.sh"
need gpg python3
EXPORT_ONLY=0
[ "${1:-}" = --export-public ] && EXPORT_ONLY=1
EXPECT=${OMAXIAN_SIGN_KEY:-5CD4C2DB72E18C42DB59FD87F899ACD0AF4C4E75}
EXPECT=${EXPECT%!}
if [ -z "${GNUPGHOME:-}" ]; then
	export GNUPGHOME="${HOME}/.gnupg"
fi
[ -d "$GNUPGHOME" ] || die "no keyring at $GNUPGHOME (import the signing subkey into your local keyring; this script will not generate one)"
gpg --batch --list-secret-keys "$EXPECT" >/dev/null 2>&1 \
	|| die "signing key $EXPECT is not in $GNUPGHOME"
if gpg --batch --list-keys "$EXPECT" | grep -q 'DO NOT TRUST'; then
	die "refusing the throwaway test key $EXPECT"
fi

pub="${OMAXIAN_KEY_DIR:-$TOPDIR/keys/public}"
mkdir -p "$pub"
# Public primary + subkeys. No secret material is written.
gpg --batch --export "$EXPECT" > "$pub/omaxian-archive-keyring.pgp"
printf '%s\n' "$EXPECT" > "$pub/fingerprint"
bash "$TOPDIR/scripts/check-image-keyring.sh" "$pub/omaxian-archive-keyring.pgp"
msg "exported public keyring for $EXPECT -> $pub (no secret key written)"
[ "$EXPORT_ONLY" = 1 ] && exit 0

[ -d "$LOCALREPO/dists/$OMAXIAN_APT_SUITE" ] || die "no repo at $LOCALREPO (run scripts/make-repo.sh first)"
amd_packages="$LOCALREPO/dists/$OMAXIAN_APT_SUITE/main/binary-amd64/Packages"
[ -f "$amd_packages" ] || die "repo has no binary-amd64 Packages"
python3 "$TOPDIR/scripts/publish-binary-all.py" "$LOCALREPO" "$OMAXIAN_APT_SUITE"
rel="$LOCALREPO/dists/$OMAXIAN_APT_SUITE/Release"
grep -q '^Architectures:.*all' "$rel" || die "Release still does not list architecture all"
# Clear-sign Release. The secret stays in the keyring.
gpg --batch --yes --local-user "${EXPECT}!" --clearsign --output "$rel.asc" "$rel"
# gpg --clearsign names the output; move to InRelease. A .asc beside Release
# is not what apt reads.
mv "$rel.asc" "$LOCALREPO/dists/$OMAXIAN_APT_SUITE/InRelease"
gpg --batch --yes --local-user "${EXPECT}!" --detach-sign --output "$LOCALREPO/dists/$OMAXIAN_APT_SUITE/Release.gpg" "$rel"
cp "$pub/omaxian-archive-keyring.pgp" "$LOCALREPO/omaxian-archive-keyring.pgp"
gpgv --keyring "$LOCALREPO/omaxian-archive-keyring.pgp" \
	"$LOCALREPO/dists/$OMAXIAN_APT_SUITE/InRelease"
gpgv --keyring "$LOCALREPO/omaxian-archive-keyring.pgp" \
	"$LOCALREPO/dists/$OMAXIAN_APT_SUITE/Release.gpg" "$rel"
msg "signed $LOCALREPO with $EXPECT. Nothing uploaded."
