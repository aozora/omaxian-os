#!/bin/bash
# patch-shell.sh <tree> : fixes applied to the pinned shell for this ISO.
# <tree> holds .local/share/omarchy (a home template or the vendored source).
set -euo pipefail
TS="$1/.local/share/omarchy/bin/omarchy-theme-set"
# feh is not installed: omarchy-theme-set must paint the background with
# hsetroot (the shell only tries xwallpaper and feh, leaving a black desktop)
if ! grep -q 'hsetroot -cover "$bg"' "$TS"; then
	sed -i 's|^  elif command -v feh >/dev/null 2>&1; then$|  elif command -v hsetroot >/dev/null 2>\&1; then\n    hsetroot -cover "$bg" \|\| true\n&|' "$TS"
	grep -q 'hsetroot -cover "$bg"' "$TS" || { echo "patch-shell: no feh branch in $TS" >&2; exit 1; }
fi
