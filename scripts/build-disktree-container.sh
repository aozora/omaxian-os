#!/bin/bash
# Build disktree (and its static disktree-cli helper) inside a Devuan
# excalibur container, so the binary links against the image's glibc (2.41)
# and not the build host's. Rootless podman; rustup inside the container
# (toolchain from the source's rust-toolchain.toml).
#
#   build-disktree-container.sh <disktree-src> <outdir>
#     -> <outdir>/disktree, <outdir>/disktree-cli
#   OMAXIAN_DISKTREE_IMAGE   container image (default docker.io/devuan/devuan:excalibur)
. "$(dirname "$0")/lib.sh"
need podman jq
SRC=$(realpath "${1:?disktree source}")
OUT=${2:?outdir}
IMAGE=${OMAXIAN_DISKTREE_IMAGE:-docker.io/devuan/devuan:excalibur}
[ -f "$SRC/Cargo.toml" ] || die "not a disktree tree: $SRC"
mkdir -p "$OUT"; OUT=$(realpath "$OUT")
CACHE="$BUILDDIR/cache/disktree-container"; mkdir -p "$CACHE/rustup" "$CACHE/cargo" "$CACHE/target"
pkgs=$(jq -r '.apt_build[]' "$SRC/omaxian.deps.json" | tr '\n' ' ')
msg "disktree: container build in $IMAGE ($(podman image inspect "$IMAGE" --format '{{.Digest}}' 2>/dev/null || echo 'pull'))"
podman run --rm --network=host \
	-v "$SRC:/src:ro" -v "$OUT:/out" -v "$CACHE/rustup:/opt/rustup" -v "$CACHE/cargo:/opt/cargo" -v "$CACHE/target:/build/target" \
	-e RUSTUP_HOME=/opt/rustup -e CARGO_HOME=/opt/cargo -e PKGS="$pkgs" \
	"$IMAGE" bash -euc '
		export DEBIAN_FRONTEND=noninteractive PATH=/opt/cargo/bin:$PATH
		apt-get update -qq
		apt-get install -y -qq --no-install-recommends ca-certificates curl make git $PKGS >/dev/null
		command -v rustup >/dev/null || curl --proto "=https" --tlsv1.2 -fsSL https://sh.rustup.rs \
			| sh -s -- -y --default-toolchain none --profile minimal --no-modify-path
		mkdir -p /build && tar -C /src --exclude=./target -cf - . | tar -C /build -xf -
		cd /build
		rustup show active-toolchain || rustup toolchain install
		rustup target add x86_64-unknown-linux-musl aarch64-unknown-linux-musl
		make build
		cp target/portable/disktree /out/disktree
		cp target/x86_64-unknown-linux-musl/release/disktree-cli /out/disktree-cli
		echo "container $(getconf GNU_LIBC_VERSION)"
	'
[ -x "$OUT/disktree" ] && [ -x "$OUT/disktree-cli" ] || die "container build produced no disktree / disktree-cli in $OUT"
bash "$TOPDIR/scripts/check-glibc.sh" "$OUT"
msg "disktree: container build done -> $OUT ($(sha256sum "$OUT/disktree" | cut -c1-16)…)"
