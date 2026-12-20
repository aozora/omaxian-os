#!/usr/bin/env bash
# The login hook that applies the GTK theme mode (Xsession.d/80omaxian-gtk-theme),
# sourced by sh with set -e, as /etc/X11/Xsession does.
set -u
TOP=$(cd "$(dirname "$0")/.." && pwd)
HOOK="$TOP/packages/omaxian-session/files/etc/X11/Xsession.d/80omaxian-gtk-theme"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
fail=0
ok() { echo "ok   $1"; }
no() { echo "FAIL $1"; fail=1; }

run() { HOME="$T/home" sh -ec ". '$HOOK'; echo alive" 2>&1; }

mkdir -p "$T/home"
[[ $(run) == alive ]] && ok "no shell in the home: login goes on" || no "no shell in the home: login goes on"

bin="$T/home/.local/share/omarchy/bin"
mkdir -p "$bin"
cat >"$bin/omarchy-theme-set-gtk" <<'EOF'
#!/bin/sh
echo "$OMARCHY_PATH|${PATH%%:*}" >"$HOME/ran"
exit 1
EOF
chmod +x "$bin/omarchy-theme-set-gtk"
out=$(run)
if [[ $(id -u) -eq 0 ]]; then
	ok "running as root: hook skipped by design"
else
	[[ $out == alive ]] && ok "a failing theme script does not stop the login" || no "a failing theme script does not stop the login"
	[[ $(cat "$T/home/ran" 2>/dev/null) == "$T/home/.local/share/omarchy|$bin" ]] &&
		ok "theme script runs with OMARCHY_PATH and PATH" || no "theme script runs with OMARCHY_PATH and PATH"
fi
exit $fail
