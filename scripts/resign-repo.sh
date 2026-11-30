#!/bin/bash
# Compatibility name. Signing is scripts/sign-repo.sh, which uses the key
# already in the local keyring and does not import a secret from the
# environment. OMAXIAN_SIGNING_KEY is ignored on purpose so a secret is not
# passed through the process environment.
. "$(dirname "$0")/lib.sh"
if [ -n "${OMAXIAN_SIGNING_KEY:-}" ]; then
	die "do not pass the signing secret in OMAXIAN_SIGNING_KEY. Import it into your local keyring and run scripts/sign-repo.sh"
fi
exec "$TOPDIR/scripts/sign-repo.sh" "$@"
