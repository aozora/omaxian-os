#!/bin/bash
# config/optional-groups.list -> Calamares netinstall.conf (local groups)
#   gen-netinstall.sh <optional-groups.list> <netinstall.conf> [more.list ...] [--appimages <appimages.manifest>]
# (the full ISO adds config/optional-groups-full.list; --appimages adds the
# "Apps (AppImages)" group, one ticked checkbox per class "pick" row, and the
# "Extra apps (downloaded after install)" group: one unselected checkbox per
# class "optional" row of the manifest)
#   gen-netinstall.sh --optional-flatpaks <list> [more.list ...] <out>
# writes "group-id|app-id" lines (field 6) for omaxian-firstboot / the full build
#
# Field 7 of a group line (optional) is a parent name. Rows that share one
# are subgroups of that parent ("Internet applications" holds Telegram and
# Discord). Flatpak and AppImage picks are hidden children named with the
# omaxian-pick marker; the visible name is the short app name.
set -eu
if [ "${1:-}" = --optional-flatpaks ]; then
	shift; out=${*: -1}; set -- "${@:1:$#-1}"
	{ echo "# GENERATED from config/optional-groups.list (field 6) by scripts/gen-netinstall.sh"
	  grep -hvE '^\s*(#|$)' "$@" | while IFS='|' read -r id name desc sel pkgs fps parent; do
		for f in $fps; do echo "$id|$f"; done; done; } > "$out"
	exit 0
fi
exec python3 "$(dirname "$0")/gen-netinstall.py" "$@"
