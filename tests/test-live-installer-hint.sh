#!/bin/bash
# Live installer discoverability: live-installer-hint setup/notify, and the
# Omaxian launcher ranking for "install" (uses the shell's AppSearch.js +
# hidden-entries.sh from build/src/omaxian when present, needs node).
set -u
T=$(cd "$(dirname "$0")/.." && pwd); P=$T/packages/omaxian-calamares-settings/files
H=$P/usr/libexec/omaxian/live-installer-hint
W=$(mktemp -d); trap 'rm -rf "$W"' EXIT; fail=0
ok() { echo "ok   $*"; }; ko() { echo "FAIL $*"; fail=1; }
# fake system data dir: stock calamares + gdebi + ours
mkdir -p "$W/share/applications" "$W/home/.config/i3/config.d" "$W/bin"
printf '[Desktop Entry]\nType=Application\nName=Install System\nExec=sh -c "pkexec calamares"\nKeywords=installer;\n' > "$W/share/applications/calamares.desktop"
printf '[Desktop Entry]\nType=Application\nName=GDebi Package Installer\nExec=gdebi-gtk\n' > "$W/share/applications/gdebi.desktop"
cp "$P/usr/share/applications/omaxian-install.desktop" "$W/share/applications/"
# hint uses /usr/share/applications/omaxian-install.desktop: run on a copy pointed at $P
sed "s|/usr/share/applications/omaxian-install.desktop|$P/usr/share/applications/omaxian-install.desktop|" "$H" > "$W/hint"; chmod +x "$W/hint"
HOME=$W/home PATH=/usr/bin:/bin "$W/hint" setup
grep -q '^NoDisplay=true' "$W/home/.local/share/applications/calamares.desktop" && ok "stock calamares.desktop hidden for the live user" || ko "calamares override"
grep -q 'bindsym Mod4+Shift+i exec --no-startup-id /usr/bin/omaxian-install' "$W/home/.config/i3/config.d/90-omaxian-live-installer.conf" && ok "i3 Super+Shift+I" || ko "i3 binding"
[ ! -e "$W/home/Desktop/omaxian-install.desktop" ] && ok "no ~/Desktop shortcut (i3 draws no icons)" || ko "desktop shortcut still installed"
M=$W/home/.config/omarchy/extensions/omarchy-menu.jsonc
if command -v node >/dev/null; then
	chk_menu() { node -e '
const s=require("fs").readFileSync(process.argv[1],"utf8").replace(/^\s*\/\/[^\n]*(\n|$)/gm,"").replace(/,(\s*[}\]])/g,"$1");
const j=JSON.parse(s), i=j["omaxian-install"]; if(!i||i.action!="/usr/bin/omaxian-install"||i.label!="Install Omaxian OS") process.exit(1);
if(process.argv[2] && !j[process.argv[2]]) process.exit(2);' "$M" "${1:-}"; }
	chk_menu && ok "Omaxian Menu item (new extension file)" || ko "menu item"
	# existing user extension: merged, not clobbered, not duplicated on re-run
	printf '{\n  "mine": {"label": "Mine", "action": "true"}\n}\n' > "$M"
	HOME=$W/home PATH=/usr/bin:/bin "$W/hint" setup; HOME=$W/home PATH=/usr/bin:/bin "$W/hint" setup
	chk_menu mine && [ "$(grep -c '"omaxian-install"' "$M")" = 1 ] && ok "menu item merged into an existing extension file" || ko "menu merge ($(cat "$M"))"
else echo "skip menu item (no node)"; fi
# omaxian-install: no "exec pkexec" (orphaned pkexec refuses to run), exact
# command line of the polkit rule, single instance
L=$P/usr/bin/omaxian-install
! grep -q '^[^#]*exec .*pkexec' "$L" && ok "omaxian-install keeps pkexec's parent alive" || ko "exec pkexec in omaxian-install"
grep -q '^/usr/bin/pkexec /usr/bin/env DISPLAY="$D" XAUTHORITY="$X" PATH="$B"' "$L" && ok "omaxian-install command line" || ko "omaxian-install command line"
printf '#!/bin/sh\necho "$*" >> %s/pk.log\n' "$W" > "$W/bin/pkexec"; chmod +x "$W/bin/pkexec"
sed "s|/usr/bin/pkexec|$W/bin/pkexec|" "$L" > "$W/oi"; chmod +x "$W/oi"
printf '#!/bin/sh\nexit 1\n' > "$W/bin/pgrep"; chmod +x "$W/bin/pgrep"
env -u DISPLAY -u XAUTHORITY -u DBUS_SESSION_BUS_ADDRESS -u XDG_RUNTIME_DIR HOME=/home/x PATH=$W/bin:/usr/bin:/bin "$W/oi"
B=/usr/libexec/omaxian/calamares-bin:/usr/sbin:/usr/bin:/sbin:/bin
grep -qx "/usr/bin/env DISPLAY=:0 XAUTHORITY=/home/x/.Xauthority PATH=$B OMAXIAN_SESSION_BUS= OMAXIAN_RUNTIME_DIR= calamares" "$W/pk.log" && ok "omaxian-install defaults DISPLAY/XAUTHORITY" || ko "omaxian-install env ($(cat "$W/pk.log"))"
printf '#!/bin/sh\nexit 0\n' > "$W/bin/pgrep"; : > "$W/pk.log"
HOME=/home/x PATH=$W/bin:/usr/bin:/bin "$W/oi"; [ ! -s "$W/pk.log" ] && ok "omaxian-install: single instance" || ko "second instance started"
rm -f "$W/bin/pgrep"
# calamares-bin/xdg-open: root + PKEXEC_UID runs the real xdg-open as that user
O=$P/usr/libexec/omaxian/calamares-bin/xdg-open
printf '#!/bin/sh\ncase "$1" in -u) echo 0 ;; -nu) echo live ;; esac\n' > "$W/bin/id"
printf '#!/bin/sh\necho "live:x:1000:1000::%s/home:/bin/bash"\n' "$W" > "$W/bin/getent"
printf '#!/bin/sh\necho "$*" > %s/ru.log\n' "$W" > "$W/bin/runuser"
chmod +x "$W/bin/id" "$W/bin/getent" "$W/bin/runuser"
sed "s|/usr/sbin/runuser|$W/bin/runuser|" "$O" > "$W/xo"; chmod +x "$W/xo"
PKEXEC_UID=1000 DISPLAY=:0 XAUTHORITY=/x OMAXIAN_SESSION_BUS=unix:path=/run/bus OMAXIAN_RUNTIME_DIR=/run/user/1000 PATH=$W/bin:/usr/bin:/bin "$W/xo" https://example.org/issues
case "$(cat "$W/ru.log" 2>/dev/null)" in
	"-u live -- /usr/bin/env HOME=$W/home USER=live "*" DBUS_SESSION_BUS_ADDRESS=unix:path=/run/bus XDG_RUNTIME_DIR=/run/user/1000 /usr/bin/xdg-open https://example.org/issues") ok "calamares xdg-open drops to the live user" ;;
	*) ko "calamares xdg-open ($(cat "$W/ru.log" 2>/dev/null))" ;;
esac
[ -x "$P/usr/libexec/omaxian/calamares-bin/xdg-open" ] && ok "calamares xdg-open executable" || ko "calamares xdg-open mode"
rm -f "$W/bin/id" "$W/bin/getent" "$W/bin/runuser"
# autostart is wired in the live-only hook
grep -q 'live-installer-hint autostart' "$P/etc/X11/Xsession.d/38omaxian-live-installer" && ok "autostart wired in the live hook" || ko "autostart hook"
# notify: once, with the Install action
printf '#!/bin/sh\necho "$*" >> %s/notify.log\n' "$W" > "$W/bin/notify-send"; chmod +x "$W/bin/notify-send"
HOME=$W/home PATH=$W/bin:/usr/bin:/bin "$W/hint" notify; HOME=$W/home PATH=$W/bin:/usr/bin:/bin "$W/hint" notify
[ "$(wc -l < "$W/notify.log")" = 1 ] && grep -q 'install=Install Omaxian OS' "$W/notify.log" && ok "one-time notification with Install action" || ko "notification ($(cat "$W/notify.log" 2>/dev/null))"
# Xsession hook is live-only and the installed system drops it
grep -q "grep -qw 'boot=live' /proc/cmdline" "$P/etc/X11/Xsession.d/38omaxian-live-installer" && ok "hook gated on boot=live" || ko "hook gate"
grep -q '38omaxian-live-installer' "$P/usr/libexec/omaxian/calamares-post" && ok "calamares-post removes the hook" || ko "calamares-post"
# polkit: passwordless only for omaxian-install's "env ... calamares", sudo group, boot=live
RULE=$P/etc/polkit-1/rules.d/49-omaxian-live-installer.rules
grep -q '49-omaxian-live-installer.rules' "$P/usr/libexec/omaxian/calamares-post" && ok "calamares-post removes the polkit rule" || ko "calamares-post polkit rule"
if command -v node >/dev/null && [ -f "$RULE" ]; then
	res=$(node -e '
const s=require("fs").readFileSync(process.argv[1],"utf8"); let rule, live=true;
const polkit={addRule:f=>rule=f,Result:{YES:"Y",NOT_HANDLED:"n"},spawn:a=>{if(!live) throw new Error("exit 1")}};
eval(s);
const a=(p,c)=>({id:"org.freedesktop.policykit.exec",lookup:k=>k=="program"?p:c}), sudo={isInGroup:g=>g=="sudo"}, other={isInGroup:g=>false};
const C="/usr/bin/env DISPLAY=:0 XAUTHORITY=/home/omaxian/.Xauthority PATH=/usr/libexec/omaxian/calamares-bin:/usr/sbin:/usr/bin:/sbin:/bin OMAXIAN_SESSION_BUS=unix:path=/run/user/1000/bus,guid=ab OMAXIAN_RUNTIME_DIR=/run/user/1000 calamares";
const out=[rule(a("/usr/bin/env",C),sudo), rule(a("/usr/bin/env","/usr/bin/env bash"),sudo), rule(a("/usr/bin/bash","/usr/bin/bash"),sudo), rule(a("/usr/bin/env",C),other), rule(a("/usr/bin/env",C.replace("PATH=","PATH=/tmp:")),sudo)];
live=false; out.push(rule(a("/usr/bin/env",C),sudo)); console.log(out.join(""));' "$RULE")
	[ "$res" = Ynnnnn ] && ok "polkit rule: installer yes; other programs, non-sudo, other PATH, non-live no" || ko "polkit rule: $res"
else echo "skip polkit rule (no node)"; fi
# launcher ranking
S=$T/build/src/omaxian/omaxian/.local/share/omarchy/shell/services
if command -v node >/dev/null && [ -f "$S/AppSearch.js" ] && [ -f "$S/hidden-entries.sh" ]; then
	hidden=$(HOME=$W/home XDG_DATA_DIRS=$W/share bash "$S/hidden-entries.sh" i3 | tr '\n' ',')
	first=$(node -e '
const S=require(process.argv[1]), fs=require("fs"), path=require("path");
const hidden=new Set(process.argv[3].split(",").filter(Boolean));
const d=process.argv[2], e=fs.readdirSync(d).map(f=>{const t=fs.readFileSync(path.join(d,f),"utf8");
 const g=k=>(t.match(new RegExp("^"+k+"=(.*)$","m"))||[])[1]||"";
 return {id:f.replace(/\.desktop$/,""),name:g("Name"),genericName:g("GenericName"),comment:g("Comment"),keywords:g("Keywords").split(";").filter(Boolean)}});
const r=S.sortedEntries(e,"install",x=>hidden.has(x.id)); console.log(r.map(x=>x.entry.id).join(" "));' "$S/AppSearch.js" "$W/share/applications" "$hidden")
	[ "${first%% *}" = omaxian-install ] && ok "\"install\" -> $first" || ko "ranking: $first (hidden: $hidden)"
else echo "skip ranking (no node or shell sources)"; fi
exit $fail
