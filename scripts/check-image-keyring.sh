#!/bin/bash
# Exit 0 when <keyring> may be copied into a publishable image.
# A missing file or a throwaway "DO NOT TRUST" key is refused unless
# OMAXIAN_ALLOW_TEST_KEY=1 (that still cannot finish an ISO: build-rootfs
# finalize rejects the same marker).
#   check-image-keyring.sh <omaxian-archive-keyring.pgp>
set -eu
KR=${1:?keyring}
if [ ! -s "$KR" ]; then
	echo "check-image-keyring: no public keyring at $KR" >&2
	exit 1
fi
if grep -a -q 'DO NOT TRUST' "$KR"; then
	if [ "${OMAXIAN_ALLOW_TEST_KEY:-}" = 1 ]; then
		echo "check-image-keyring: allowing throwaway key because OMAXIAN_ALLOW_TEST_KEY=1" >&2
		exit 0
	fi
	echo "check-image-keyring: refusing throwaway test keyring in a publishable image" >&2
	exit 1
fi
exit 0
