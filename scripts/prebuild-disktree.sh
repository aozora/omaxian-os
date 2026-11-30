#!/bin/bash
# Build disktree 1.5.0 on the image host. Upstream publishes no binary for
# this pin (community-apps/disktree/.omaxian-upstream-commit). The result is
# installed into a home prefix the same way install.sh's prebuilt path would
# (binary, desktop, icon). The installed system never runs cargo or make.
#
#   prebuild-disktree.sh <disktree-src> <home>
#   OMAXIAN_DISKTREE_BIN=/path/to/elf   install this file, do not compile
#                                       (disktree-cli: OMAXIAN_DISKTREE_CLI_BIN, default the
#                                       disktree-cli next to it, if there is one)
# Without OMAXIAN_DISKTREE_BIN it compiles on this host only when the host's
# glibc is not newer than the image's (OMAXIAN_GLIBC_MAX, 2.41); otherwise it
# builds in a Devuan excalibur container (scripts/build-disktree-container.sh).
# Either way scripts/check-glibc.sh must pass on the installed binaries.
. "$(dirname "$0")/lib.sh"
SRC=${1:?disktree source}
HOME_OUT=${2:?home prefix}
[ -f "$SRC/Cargo.toml" ] || die "not a disktree tree: $SRC"
[ ! -f "$SRC/.omaxian-prebuilt" ] || die "disktree has an upstream pin; do not host-build it"
ver=$(sed -n 's/^version = "\(.*\)"/\1/p' "$SRC/Cargo.toml" | head -1)
[ "$ver" = "1.5.0" ] || die "disktree Cargo.toml version is ${ver:-missing}, need 1.5.0"
commit=$(tr -d '[:space:]' < "$SRC/.omaxian-upstream-commit")
[ "$commit" = "73bdbb305d86dc7dbea60041c0df7e6963903790" ] \
	|| die "disktree upstream commit is ${commit:-missing}, need 73bdbb305d86dc7dbea60041c0df7e6963903790"
bindir="$HOME_OUT/.local/bin"
appdir="$HOME_OUT/.local/share/applications"
icondir="$HOME_OUT/.local/share/icons/hicolor/scalable/apps"
mkdir -p "$bindir" "$appdir" "$icondir" "$HOME_OUT/.local/share/omaxian"
host_glibc=$(getconf GNU_LIBC_VERSION 2>/dev/null | awk '{print $2}') || host_glibc=""
glibc_max=${OMAXIAN_GLIBC_MAX:-2.41}
if [ -z "${OMAXIAN_DISKTREE_BIN:-}" ] && [ "$(printf '%s\n%s\n' "${host_glibc:-0}" "$glibc_max" | sort -V | tail -1)" != "$glibc_max" ]; then
	msg "disktree: host glibc $host_glibc is newer than the image's $glibc_max: building in a container"
	bash "$TOPDIR/scripts/build-disktree-container.sh" "$SRC" "$BUILDDIR/disktree-container"
	OMAXIAN_DISKTREE_BIN="$BUILDDIR/disktree-container/disktree"
fi
if [ -n "${OMAXIAN_DISKTREE_BIN:-}" ]; then
	[ -f "$OMAXIAN_DISKTREE_BIN" ] || die "OMAXIAN_DISKTREE_BIN is not a file"
	install -m 0755 "$OMAXIAN_DISKTREE_BIN" "$bindir/disktree"
	cli=${OMAXIAN_DISKTREE_CLI_BIN:-$(dirname "$OMAXIAN_DISKTREE_BIN")/disktree-cli}
	if [ -f "$cli" ]; then install -m 0755 "$cli" "$bindir/disktree-cli"; fi
	msg "disktree: installed supplied binary $OMAXIAN_DISKTREE_BIN (no compile here)"
else
	need curl make
	export RUSTUP_HOME="${RUSTUP_HOME:-$BUILDDIR/cache/rustup}"
	export CARGO_HOME="${CARGO_HOME:-$BUILDDIR/cache/cargo}"
	mkdir -p "$RUSTUP_HOME" "$CARGO_HOME"
	export PATH="$CARGO_HOME/bin:$PATH"
	if ! command -v rustup >/dev/null 2>&1; then
		msg "disktree: installing rustup into $RUSTUP_HOME (image host only)"
		curl --proto '=https' --tlsv1.2 -fsSL https://sh.rustup.rs | \
			sh -s -- -y --default-toolchain 1.97 --profile minimal --no-modify-path
	fi
	# shellcheck disable=SC1091
	[ -f "$CARGO_HOME/env" ] && . "$CARGO_HOME/env"
	msg "disktree: rustup toolchain 1.97 and musl helpers (image host only)"
	( cd "$SRC" && rustup show && rustup target add x86_64-unknown-linux-musl aarch64-unknown-linux-musl )
	msg "disktree: make install on the image host"
	make -C "$SRC" install \
		PREFIX="$HOME_OUT/.local" \
		BINDIR="$bindir" \
		APPDIR="$appdir" \
		ICONDIR="$icondir"
fi
[ -x "$bindir/disktree" ] || die "disktree binary was not installed"
bash "$TOPDIR/scripts/check-glibc.sh" "$bindir/disktree" $( [ -f "$bindir/disktree-cli" ] && echo "$bindir/disktree-cli" )
if [ -f "$SRC/assets/disktree.svg" ]; then
	install -m 0644 "$SRC/assets/disktree.svg" "$icondir/disktree.svg"
fi
if [ -f "$SRC/packaging/disktree.desktop.in" ]; then
	sed -e "s|@BINDIR@|$bindir|" -e "s|@VERSION@|$ver|" \
		"$SRC/packaging/disktree.desktop.in" > "$appdir/disktree.desktop"
	chmod 0644 "$appdir/disktree.desktop"
fi
if [ -f "$SRC/omaxian/i3-disktree.conf" ]; then
	mkdir -p "$HOME_OUT/.config/i3/config.d"
	install -m 0644 "$SRC/omaxian/i3-disktree.conf" "$HOME_OUT/.config/i3/config.d/disktree.conf"
fi
sha=$(sha256sum "$bindir/disktree" | awk '{print $1}')
printf '%s\n' "$sha" > "$HOME_OUT/.local/share/omaxian/disktree.sha256"
echo ">> sha256 ok host-built disktree $ver ($sha)"
msg "disktree $ver installed at $bindir/disktree (device will not compile it)"
