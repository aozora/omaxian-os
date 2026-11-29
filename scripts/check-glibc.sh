#!/bin/bash
# Fail if any dynamically linked ELF under the given paths (dirs, files or
# .deb files) needs a glibc symbol version newer than the image's glibc.
#   check-glibc.sh <path|file.deb> ...
#   OMAXIAN_GLIBC_MAX   default 2.41 (Devuan excalibur libc6)
. "$(dirname "$0")/lib.sh"
need objdump file dpkg-deb
MAX=${OMAXIAN_GLIBC_MAX:-2.41}
bad=0; n=0; T=""
trap '[ -z "$T" ] || rm -rf "$T"' EXIT
scan() { # dir-or-file label
	local f v
	while IFS= read -r -d '' f; do
		# no "| grep -q" here: under pipefail an early-closing grep can make the
		# pipeline fail (SIGPIPE) and silently skip a file
		[ "$(head -c4 "$f" 2>/dev/null | tr -d '\0')" = $'\x7fELF' ] || continue
		case "$(file -b "$f")" in *"dynamically linked"*) ;; *) continue ;; esac
		n=$((n+1))
		syms=$(objdump -T "$f" 2>/dev/null) || die "glibc check: objdump -T failed on $f"
		# no versioned GLIBC_ symbol (e.g. a cgo Go binary) means no minimum glibc
		v=$(printf '%s\n' "$syms" | { grep -o 'GLIBC_[0-9][0-9.]*' || true; } | sed 's/GLIBC_//' | sort -uV | tail -1)
		[ -n "$v" ] || continue
		if [ "$(printf '%s\n%s\n' "$v" "$MAX" | sort -V | tail -1)" != "$MAX" ]; then
			warn "glibc: $2${f#$1} needs GLIBC_$v (> $MAX)"; bad=1
		fi
	done < <(find "$1" -type f -size +1k -print0 2>/dev/null)
}
for p; do
	case "$p" in
	*.deb) [ -n "$T" ] || T=$(mktemp -d); rm -rf "$T/x"; mkdir -p "$T/x"
		dpkg-deb -x "$p" "$T/x"; scan "$T/x" "${p##*/}:" ;;
	*) [ -e "$p" ] || die "check-glibc: no such path $p"; scan "$p" "$p" ;;
	esac
done
[ "$bad" = 0 ] || die "glibc check failed: binaries above need a glibc newer than $MAX"
msg "glibc check: $n dynamic ELF(s) need at most GLIBC_$MAX"
