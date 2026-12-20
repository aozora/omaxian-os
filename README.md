# Omaxian OS

**Release 0.4.4 "Tato Shippuden"** (os-release `VERSION="0.4.4 (Tato Shippuden)"`,
`VERSION_ID=0.4.4`, `VERSION_CODENAME=tato-shippuden`; previous release 0.4.3;
the Devuan base codename is in `DEVUAN_CODENAME=excalibur` / `DEBIAN_CODENAME=trixie`,
apt keeps using its own sources).

A Devuan 6 "Excalibur" based live/installable distribution with the
[Omaxian](https://github.com/aozora/omaxian) desktop (v1.3.8) as the only session (no XFCE desktop and no Thunar since 0.2; only
xfce4-power-manager + xfconf, which the Omaxian shell runs). No systemd: sysvinit + eudev
+ elogind, XLibre X server, PipeWire per user, Linux 7.x and Mesa from excalibur-backports.

One image is made, `omaxian-0.4.3-tato-shippuden-amd64.iso`: desktop, core apps and
VoxType voice dictation (the speech model is downloaded on first use, docs/voxtype.md).
The optional app groups (Chromium, Thunderbird, Graphics, Internet applications
Telegram / Discord, Packet, Gear Lever, Containers, Virtualization, AppImages
LocalSend / ElecWhat / Obsidian / MarkText, all ticked by default) are picked on the
installer's Applications page and installed from the network, or by the first-boot
service when offline. Flatpaks and AppImages are fetched on first boot (the picked
ones), except ONLYOFFICE (AppImage bundled, in `~/AppImages` with a menu entry from
the first login). Chromium is also in the image because Typecase needs it. A Community
plugins page picks optional shell plugins (the live session loads only the default
plugins).

At the first login of an installed system a welcome window explains how to add apps,
set up VoxType and manage plugins (Omaxian Menu > Welcome reopens it). Setup >
Plugins > **Change installed plugins** adds or removes community plugins.

The live image has no man pages/docs and only en/it translations (dpkg
path-excludes, live only); installed systems get the normal dpkg policy back,
`sudo omaxian-restore-docs` reinstalls the stripped files.

Both boot BIOS and UEFI (hybrid grub-mkrescue image, GRUB theme), run a live
session (live-boot + live-config-sysvinit, user `omaxian`) and install with
Calamares (branding `omaxian`), which removes the live packages and installs
grub-pc or grub-efi-amd64 to match the firmware. "Erase disk", "Replace a
partition" and "Install alongside" make a separate, unencrypted 1 GiB `/boot`, so an encrypted system asks
for the disk password once, on the Omaxian boot screen, and uses LUKS2 (since 0.4.2).

### Apps and defaults (0.3)

- **Community apps**: every app in Omaxian's `community-apps/` is in every
  home on both ISOs (seeded from the omaxian-session home template, built by
  `scripts/build-community-apps.sh`). Every app installs the sha256-pinned
  binary from its `.omaxian-prebuilt` (shell v1.2.4 CI, including flowtunes,
  fantasi and omarchy-local-ai). The build fails if an app would compile
  from source.
- **Community plugins**: the live session loads only the shell's default
  plugins. Ports in `community-plugins/` are shipped under
  `/usr/share/omaxian/community-plugins` and enabled on the installed system
  from the installer's Community plugins page. The PulseAudio speaker
  calibrator is not enabled together with the PipeWire one.
- **Viewers**: OmaView is the default for the image and video types its
  desktop file claims. OmaView refuses PDF, so document types are not
  associated with it. Audio types go to MyGo Music. vlc, imv and nsxiv are
  not installed.
- **Also installed**: chezmoi, rustic, xsecurelock, shellcheck, slop,
  heif-thumbnailer, qt6-image-formats-plugins (the last two were already
  pulled in for 0.2.1), Typecase (Chromium app window), MyGo Music.
- **File manager**: the installer's *File manager* page picks Strata (default)
  or Folio; both stay installed. The choice goes to `/etc/omaxian/file-manager`
  and the user's `~/.config/mimeapps.list` (`inode/directory`), which the
  shell's Super+Shift+F (`omarchy-launch-files` → `xdg-mime`) opens. Change it
  later with `omaxian-default-file-manager strata|folio`.
- **OnlyOffice**: every user (live, installer-created, later ones via
  `/etc/skel`) gets `~/.config/onlyoffice/DesktopEditors.conf` with
  `[General] titlebar=system`, merged into an existing file.

### Hardware support (no systemd)

Both ISOs carry the laptop/VM support packages in `config/package-lists/00-base.list`
(chrony, thermald, iio-sensor-proxy, switcheroo-control, bolt, ipp-usb,
sane-airscan, intel-media-va-driver, open-vm-tools, cifs-utils, Intel/Cirrus/SOF
firmware, alsa-ucm-conf). Debian starts several of them only from systemd units,
so `omaxian-base` adds sysvinit scripts `omaxian-thermald` (Intel CPUs, not in
VMs), `omaxian-iio-sensor-proxy`, `omaxian-switcheroo-control` (2+ GPUs) and
`omaxian-bolt` (Thunderbolt present), each a no-op without the hardware, plus a
udev rule that runs `ipp-usb udev -bg` for IPP-over-USB printers. The
firmware-nonfree packages come from excalibur-backports, pinned by name
(`10-omaxian-backports.pref`). Per-model kernel options are picked at boot from
SMBIOS by `/usr/share/omaxian/grub/quirks.cfg` (live and installed GRUB,
`${omaxian_quirks}`); `/usr/lib/sysctl.d/99-omaxian-hardening.conf` turns
unprivileged BPF off (user namespaces stay on). The build fails when dpkg keeps
removed-but-not-purged packages (bootlogd, x11-common are purged) or when the
installer's removal of the live packages would autoremove anything outside the
installer stack (`/usr/libexec/omaxian/keep-manual --check`). Several of these
ideas come from LCOS (Lunduke Computer Operating System, also Devuan-based);
the implementations are our own.

## Layout

```
config/            build.conf, apt sources/prefs/keys, package-lists/*.list,
                   debconf preseed, flatpaks.list, appimages.manifest
packages/          debian packaging of the Omaxian OS packages
  omaxian-base               apt sources/pins/keyrings, os defaults, groups
  omaxian-branding           Plymouth "omaxian", GRUB theme, LightDM gtk-greeter theme, wallpapers
  omaxian-session            Omaxian v1.3.8 + Omarchy (vendored), session + home template
                             (seeds all community-apps and community-plugins);
                             update-home keeps existing homes current at login,
                             default file manager / OmaView / OnlyOffice defaults
  omaxian-typecase           Typecase font canvas (pinned commit; needs chromium)
  rustic                     rustic backup tool (upstream binary; not in Excalibur)
  omaxian-strata             Strata file manager (signed release), default for inode/directory
  omaxian-firstboot          firstboot init script: flathub + flatpaks, AppImage refresh;
                             per-user first run: Gear Lever integration;
                             omaxian-optional (add optional groups/apps later)
  omaxian-calamares-settings Calamares settings/modules, post-install script
scripts/           fetch-*, build-packages, make-repo (reprepro), build-rootfs,
                   build-iso, boot-test (QEMU), publish-r2, gen-test-key, mirror-xlibre,
                   check-present (fail the rootfs if must-have paths did not land)
tools/             qmon.py (QEMU monitor: screenshots/keys), prefetch-debs.sh, devuan-redirect-proxy.py,
                   package-sources.sh (per-release package source list)
payload/           (git-ignored) appimages/*.AppImage (ONLYOFFICE is required)
ci/github/         GitHub Actions sketch
docs/              release-process.md (build, test, sign, publish), signing-key.md, missing-packages.md, netinstall-TODO.md, voxtype.md,
                   package-sources-<version>.md, test-report-*.md
```

## Build

Host: Debian/Devuan with `mmdebstrap reprepro squashfs-tools xorriso grub-pc-bin
grub-efi-amd64-bin mtools dpkg-dev debhelper rsync jq gnupg qemu-system-x86 ovmf`.

```sh
make keys          # throwaway TEST key (real key: docs/signing-key.md)
make packages repo # out/debs + signed repo-local/
# without the signing subkey on this machine: scripts/sign-repo-local.sh (test ISO builds)
make iso           # sudo: build/rootfs -> out/omaxian-<version>-<codename>-amd64.iso
make test          # QEMU boot test, PNGs in shots/  (FW=bios|uefi SECS=900)
```

Each rootfs stage leaves a stamp in `build/rootfs.stamps/`; re-running
resumes there. Useful environment variables: `BUILD_MIRROR` (local cache/proxy),
`PREFETCH=1` (parallel .deb download), `DEB_SEED=<dir of .debs>`,
`ACCEL=kvm|tcg`, `RAM`, `DISK=<qcow2>` (install test).

`build-rootfs.sh` refuses an image that ended up with firefox, systemd,
pulseaudio or the real Xorg server. `scripts/check-present.sh` (run at
finalize, LCOS-style) fails the build if must-have paths are missing:
grub-install and BIOS/EFI GRUB modules, the Omaxian Plymouth theme and
default, LightDM + greeter, `qs`/`quickshell`, the Omaxian session and
shell tree, Strata, ydotool, and the live installer stack. The same
finalize step writes `docs/package-sources-<version>.md` (and a copy next
to the ISO) listing every installed package with version and origin.

## Apt repository

The repo is live at https://apt.omaxian.org: since omaxian-base 0.1.7 images ship
`/etc/apt/sources.list.d/omaxian.sources` with `Enabled: yes` (upgrades from
0.1.6 enable it too unless the file was customised; see the 0.1.7 changelog).
During the rootfs build that file is dpkg-diverted out of `sources.list.d`, so
build-time apt only uses the local repo and the build mirror; `s_finalize`
puts it back.

## Upgrades and home folders

The shell and community apps run from each user's home. At login after an
upgrade, `/usr/libexec/omaxian/update-home` replaces the ones that are still as
a release shipped them; it never writes settings (`update-home --dry-run` lists
what it would do). It recognises releases by the manifests in
`packages/omaxian-session/files/usr/share/omaxian/home-manifests/`. **After
publishing a release, add its `omaxian-session` manifest there:**
`dpkg-deb -x <deb> /tmp/x && python3 -I <update-home> --manifest /tmp/x/usr/share/omaxian/home-template > <version>.manifest`

## First boot

- `omaxian-firstboot` (sysvinit, runs once, not in the live session): waits for
  network (in background, as long as the machine is up; unfinished steps retry at the next boot), adds Flathub, installs `flatpaks.list` plus the optional groups'
  Flatpaks picked in the installer (Telegram, Discord, Packet, Gear Lever: field 6 of
  `config/optional-groups.list`, pick recorded in /var/lib/omaxian/optional-flatpaks.list),
  refreshes AppImages from
  `appimages.manifest` (methods github/json/url; `payload` rows have no known
  upstream URL and are reported as `?? id` in /var/log/omaxian-firstboot.log).
- AppImages (`config/appimages.manifest`, column 5 = class): ONLYOFFICE is class
  **base**: bundled in the ISO (build stage `payload`) and never re-downloaded by
  firstboot (Gear Lever updates it). ElecWhat, LocalSend, MarkText and Obsidian are
  class **pick**: each a ticked checkbox in the installer group **Apps (AppImages)**;
  unticked ones are not downloaded. BleachBit, OpenRA Dune 2000 / Red Alert /
  Tiberian Dawn and Task Manager (**bundled**) are downloaded at first boot.
  6 **optional** ones: Cursor, Grok Bot, Rebased, RustDesk, Shotcut, Teams for
  Linux, each its own unselected checkbox in the installer group **Extra apps
  (downloaded after install)**; the pick is recorded in
  /var/lib/omaxian/optional-appimages.list (netinstall marker
  `omaxian-pick:appimage:<id>`, recorded by the Calamares job `omaxianpicks` before
  the packages module) and firstboot downloads the picked ones once online (GitHub
  ones pinned to a release asset + its sha256; Cursor and Grok Bot follow their
  official release feed, no checksum published), then they land in `~/AppImages`.
- `omaxian-user-firstrun` (each user's first X session): copies AppImages to `~/AppImages`, integrates them with Gear Lever.
  Until Gear Lever is installed (before the first online boot) an AppImage
  gets a plain menu entry from its own `.desktop` and icon
  (`~/.local/share/applications/omaxian-appimage-<id>.desktop`), removed once
  Gear Lever integrates it. Gear Lever unticked in the installer: the plain entries stay.
- Every login (`omaxian-user-setup`) runs `xdg-user-dirs-update`: Desktop,
  Documents, Downloads, Music, Pictures, Videos, Templates, Public in the session
  language (e.g. Documenti, Scaricati, ... with `it_IT`).

## Optional groups and apps

The installer's **Applications** page (Calamares netinstall, generated from
`config/optional-groups.list` by `scripts/gen-netinstall.sh`) offers these groups:

| Group id | Name | Contains | Ticked by default |
|---|---|---|---|
| `browser-chromium` | Chromium | `chromium` | yes |
| `mail-thunderbird` | Thunderbird | `thunderbird` | yes |
| `graphics` | Graphics | `gimp inkscape krita` | yes |
| `chat-telegram` | Telegram | Flatpak `org.telegram.desktop` | yes |
| `chat-discord` | Discord | Flatpak `com.discordapp.Discord` | yes |
| `share-packet` | Packet | Flatpak `io.github.nozwock.Packet` (Quick Share) | yes |
| `gearlever` | Gear Lever | Flatpak `it.mijorus.gearlever` (AppImage manager) | yes |
| `containers` | Containers | `podman podman-docker podman-compose buildah docker-compose distrobox` + Flatpak `io.podman_desktop.PodmanDesktop` | yes |
| `virtualization` | Virtualization | `qemu-system-x86 qemu-system-gui qemu-utils libvirt-daemon-system libvirt-clients libvirt-daemon libvirt-daemon-driver-qemu bridge-utils virt-manager gnome-boxes spice-client-gtk` | yes |
| `wine` | Wine | WineHQ stable (adds the i386 architecture) | no |
| `dev-go` | Developer Tools / Go | latest Go from go.dev, in `/usr/local/go` | no |
| `dev-nvm` | Developer Tools / nvm and Node.js | latest nvm + Node.js LTS (per user) | no |
| `dev-pnpm` | Developer Tools / pnpm | get.pnpm.io installer (per user) | no |
| `dev-bun` | Developer Tools / Bun | bun.sh installer (per user) | no |
| `dev-gh` | Developer Tools / GitHub CLI | `gh` from cli.github.com (apt) | no |
| (one per app: `elecwhat` `localsend` `marktext` `obsidian`) | Apps (AppImages) | AppImages ElecWhat, LocalSend, MarkText, Obsidian | yes |
| (one per app) | Extra apps (downloaded after install) | AppImages Cursor, Grok Bot, Rebased, RustDesk, Shotcut, Teams for Linux | no |

apt groups are installed by Calamares when the machine is online during the
install, otherwise recorded and installed by `omaxian-firstboot` at the first
online boot; Flatpaks and AppImages are fetched at first boot.

`omaxian-optional` also offers `voice-voxtype` (`config/optional-groups-extra.list`)
for systems installed from an ISO older than 0.4.1; newer ones have VoxType already.

Wine and the developer tools are not Devuan packages: `omaxian-tool` fetches them
from their upstreams once the machine is online (first boot, or
`omaxian-optional install dev-go`). They are the latest release at that moment and
are not updated by `omaxian-optional`: Wine updates through apt, nvm, pnpm and Bun
with their own commands, and Go by removing `/usr/local/go` and installing again.
Per-user tools go to the account created by the installer.

### Adding a group or app later: `omaxian-optional`

On an installed system (needs network for apt, Flathub and downloads):

```sh
omaxian-optional                   # TUI (menu: "Add optional apps")
omaxian-optional list              # groups and AppImages, with status
omaxian-optional install containers voice-voxtype shotcut
omaxian-optional install chat-discord gearlever obsidian   # unticked in the installer
```

It asks for the password (sudo in a terminal, pkexec otherwise), installs the
group's apt packages one per apt run, its Flatpaks from Flathub (system-wide),
VoxType from the pinned upstream .deb (sha256-checked) plus `omaxian-voxtype`
(shipped in `/usr/share/omaxian/payload/debs`), downloads the AppImages that are
not bundled (`omaxian-appimage-fetch`, only the requested ids) and copies them to
the calling user's `~/AppImages` (Gear Lever integration or a plain menu entry).
It updates firstboot's records in /var/lib/omaxian, so firstboot never removes
what was added. Log: /var/log/omaxian-optional.log.

The same by hand:

```sh
sudo apt update
sudo apt install chromium                    # browser-chromium
sudo apt install thunderbird                 # mail-thunderbird
sudo apt install gimp inkscape krita         # graphics
sudo apt install podman podman-docker podman-compose buildah docker-compose distrobox   # containers
sudo apt install qemu-system-x86 qemu-system-gui qemu-utils libvirt-daemon-system libvirt-clients \
  libvirt-daemon libvirt-daemon-driver-qemu bridge-utils virt-manager gnome-boxes spice-client-gtk  # virtualization
sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
sudo flatpak install -y flathub org.telegram.desktop               # chat-telegram
sudo flatpak install -y flathub com.discordapp.Discord             # chat-discord
sudo flatpak install -y flathub io.github.nozwock.Packet           # share-packet
sudo flatpak install -y flathub it.mijorus.gearlever               # gearlever
sudo flatpak install -y flathub io.podman_desktop.PodmanDesktop    # containers (GUI)
# voice-voxtype: URL and sha256 in /usr/share/omaxian/voxtype.pin
. /usr/share/omaxian/voxtype.pin; cd /tmp && curl -fLO "$VOXTYPE_URL" \
  && echo "$VOXTYPE_SHA256  ${VOXTYPE_URL##*/}" | sha256sum -c \
  && sudo apt install "./${VOXTYPE_URL##*/}" /usr/share/omaxian/payload/debs/omaxian-voxtype_*_all.deb
# an AppImage (id from appimages.manifest), e.g. shotcut (or obsidian, localsend, ...):
sudo omaxian-optional-appimage select shotcut     # extra apps only
sudo OMAXIAN_APPIMAGE_ONLY=shotcut omaxian-appimage-fetch /var/lib/omaxian/appimages
OMAXIAN_FIRSTRUN_ONLY=shotcut omaxian-user-firstrun  # into ~/AppImages (log: ~/.local/state/omaxian/user-firstrun.log)
```

### 0.4.0 "Tato Shippuden" (round 20, published 2026-11-30)

Omaxian shell v1.3.1 (peeled commit `9d2364bef`). Strata 1.2.2 stays the
default file manager (latest stable release as of 2026-11-29). Kernel 7.x
and Mesa come from excalibur-backports, unpinned within that suite.
Community apps install from sha256-pinned pre-built binaries (omarchy-local-ai
0.18.0). disktree 1.5.0 and OmaKeePick 0.1.10 are built on the image host;
the device does not compile them. The live session loads only the shell's
default plugins. ymuse,
viewnior and the Flatpak `com.github.neithern.g4music` are removed.
`heif-thumbnailer` and `qt6-image-formats-plugins` stay. See `CHANGELOG.md`.
ISOs on https://download.omaxian.org/releases/0.4.0/.

### 0.3 "Space Cat" (round 19, published 2026-11-27)

Omaxian shell v1.2.4 (`bdf53757`). Strata 1.2.2 stays the default file manager. Kernel
7.x and Mesa come from excalibur-backports (unpinned within that suite, so
the build takes whatever is current). Every community app, including
flowtunes, fantasi and omarchy-local-ai, is installed from the shell CI's
pinned pre-built binary. Every community plugin is installed.
ISOs on https://download.omaxian.org/releases/0.3/. Build and VM results
(written before publishing): `docs/test-report-0.3.md`.

### 0.2.1 "Space Cat" (round 18, published 2026-11-16)

Omaxian shell v1.2.2: all nine community apps installed from sha256-pinned
pre-built binaries (no source builds). ISOs on
https://download.omaxian.org/releases/0.2.1/; signed apt on apt.omaxian.org
(base 0.2.1, branding 0.3.1, session 1.2.2-1; calamares-settings 0.3.0,
firstboot 0.3.0 unchanged). Tests and publish details: `docs/test-report-0.2.md`.

### 0.2 "Space Cat" (round 17, published 2026-11-15)

Omaxian shell v1.1.3, all community apps, installer file-manager page
(Strata default, or Folio), XFCE/Thunar removed, OnlyOffice titlebar=system,
plus the LCOS-derived hardware support (sysvinit scripts for thermald /
iio-sensor-proxy / switcheroo-control / bolt, firmware from backports, GRUB
per-model quirks, BPF sysctl, dpkg "rc" purge check, keep-manual).
ISOs on https://download.omaxian.org/releases/0.2/; signed apt on
apt.omaxian.org (base 0.2.0, session 1.1.3-1, calamares-settings 0.3.0,
firstboot 0.3.0, branding 0.3.0). Tests and publish details:
`docs/test-report-0.2.md`.

### Round 16 status (2026-11-08)

Round 16 published 2026-11-09 CET: GitHub `omaxian-os-build` at `4adbeb3`; ISOs on download.omaxian.org/releases/0.1/; signed apt on apt.omaxian.org (session 1.1.0-2, base 0.1.9, Strata 1.2.0-1). Exact URLs, streamed hashes and checks: `docs/test-report-0.1.md` publish round 16.
