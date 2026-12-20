# Changelog

## 0.4.4 "Tato Shippuden" (2026-12-20)

ISO and checksums: https://download.omaxian.org/releases/0.4.4/

- GTK and Qt applications follow the light or dark mode of the Omarchy theme,
  live; dark by default. A GTK theme you chose yourself is kept.
- Fixed: an AppImage integrated by Gear Lever was listed twice in the app menu.
- Fixed: AppImages added after installation were missing from the menu and from
  Gear Lever. Affected ones are repaired at the next login.
- Developer Tools: GitHub CLI (`gh`), from GitHub's apt repository.
- Synaptic is preinstalled.
- Strata 1.4.0; Omaxian shell v1.3.8. XLibre and Mesa: the newest packaged
  builds at build time.

## 0.4.3 update: Omaxian shell v1.3.6 (2026-12-15)

Package update only (`omaxian-session` 1.3.6-1), no new ISO. Installed systems
get it with `sudo apt update && sudo apt upgrade`; the shell in each home is
updated at the next login, and settings are never touched. Published to
https://apt.omaxian.org on 2026-12-15.

- Omaxian shell **v1.3.6**, still synced to Omarchy 4.6.1. **Media Viewer**
  (omaview) is now the default picture viewer for image types that have no
  default; a viewer you chose yourself is kept. Screenshots open in it.
- A system installed from the 0.4.3 ISO has v1.3.5 until its first upgrade.

## 0.4.3 "Tato Shippuden" (2026-12-14)

ISO and checksums: https://download.omaxian.org/releases/0.4.3/

- Omaxian shell **v1.3.5**, synced to **Omarchy 4.6.1**. New community app
  **omazed** (Zed theme sync); omarchy-local-ai **0.25.0**, disktree **1.6.0**,
  Omamail **0.15.2**, Folio **0.8.7**.
- The installer offers **Wine** (WineHQ stable) and a **Developer Tools**
  section: **Go**, **nvm** with Node.js LTS, **pnpm** and **Bun**. They are
  downloaded after installation; `omaxian-optional` adds them later.
- More hardware works out of the box. Added firmware for **MediaTek**,
  **Qualcomm Atheros** and **Broadcom** Wi-Fi and Bluetooth, older Marvell
  wireless, and **NVIDIA** graphics (nouveau).
- **Intel and AMD CPU microcode** updates are now installed.
- Fixed: ticking an **Extra app** or a **community plugin** in the installer now
  installs it. Since 0.4.0 the choice was silently ignored.
- Printer drivers for **Brother** lasers, **Epson** inkjets and many other models
  (Gutenprint), next to the HP ones.
- 32-bit libraries (Wine, Steam) now come from backports like the 64-bit ones,
  so they install next to the newer Mesa and PipeWire.
- The deprecated **sysstats** bar widget is no longer shipped; if it is on your
  bar, it stays. **feh** and **radeontop** are no longer installed.
- Installed systems get the new firmware, microcode and printer drivers with the
  upgrade (`sudo apt update && sudo apt upgrade`).

## 0.4.2 "Tato Shippuden" (2026-12-06)

- **Upgrades now update existing users too.** At the next login the shell and
  the bundled apps in each home folder are brought up to date. Settings are never
  touched, and neither is anything you edited: one edited shell file keeps your
  whole shell as it is. Replaced files are kept in
  `~/.local/state/omaxian/home-backup`; what happened is in
  `~/.local/state/omaxian/home-update.log`.
- Omaxian shell **v1.3.3**, synced to **Omarchy 4.6.0**: weather units follow
  the pinned place, volume keys keep the speaker balance, menu search ranks an
  app's name higher, and fixes to the agent usage panels and bar widgets.
- Community apps: omarchy-local-ai **0.22.0**, omawrite **0.7.9**, newer
  checkmate, fantasi, flowtunes and Folio. **Omamail 0.15.1** is now an app
  (it was a community plugin). Its optional bar widget is not preinstalled.
- Compressed swap in RAM (**zram**) with matching memory settings; see
  `/etc/default/omaxian-zram`.
- **ntsync** is loaded for Wine and Proton; shader caches are 4 GiB.
- Hardware video decode and encode flags for **Brave and Chromium**; turn them
  off in `/etc/default/omaxian-video-decode`.
- **AMD GPUs** show up in btop (`rocm-smi`, `rocminfo`).
- With **Folio** as the default file manager, other apps' Open and Save dialogs
  are Folio too (from the next login). With Strata nothing changes.
- **Users are no longer in the `input` group**, which let any program read every
  keyboard. `ydotool` keeps working in the local session. Upgrading removes
  existing users from the group once. **Omareel** needs it to record clicks and
  keystrokes: `sudo adduser $USER input`, then log in again.
- New wordmark on the boot screen and in the installer; the boot screen is
  centred again. Logo and wordmark come from `logo.svg` and `wordmark.svg` of the
  shell repo, so the build needs shell **v1.3.3** or newer.
- New disk password screen at boot.
- Installer: "Erase disk", "Replace a partition" and "Install alongside" create a separate 1 GiB
  `/boot` that is never encrypted. An encrypted install asks for the password
  once, on that screen, instead of first in GRUB. Kernel and initramfs are
  therefore not encrypted. The encrypted root is LUKS2 (Argon2id) instead of
  LUKS1. Systems already installed keep their partitions.

## 0.4.1 "Tato Shippuden" (2026-11-30)

- Omaxian shell **v1.3.2** (commit `d46ae5293cfd3437f38ef3320bb21b6290048254`):
  app grid under Menu > Apps, Chezmoi Hound plugin, Folio 0.7.6 and meeting
  recorder 1.9.0 (`apps-71581d4`).
- **One ISO**, `omaxian-<version>-<codename>-amd64.iso`; the full ISO is gone
  (`make iso`, `build-rootfs.sh` and `build-iso.sh` take no flavor).
- **VoxType 1.3.2** preinstalled; `omaxian-voxtype` is published in the apt repo.
  The speech model is downloaded on first use.
- Omaxian Menu > Setup > Plugins > **Change installed plugins**
  (`omaxian-plugins`).
- **Welcome window** at the first login of an installed system (also Menu >
  Welcome).
- Fix: the installer's "Omaxian Support" and "Known issues" buttons open the
  browser.
- Fix: "Add optional apps" closed at once.
- Installer: real screenshots of Strata and Folio on the file manager page.

## 0.4.0 "Tato Shippuden" (2026-11-30)

Previous release: 0.3 "Space Cat".

### Shell and apps

- Pin Omaxian shell **v1.3.1**. Annotated tag
  `edd38102e3c350b6e4df3a5ff029801b2d9ca52d`, peeled commit
  `9d2364bef7c1923ae7c614511f38745ee81e4ed8`
  (`OMAXIAN_SHELL_PIN_STATUS=pinned`).
- Community apps install from their sha256-pinned `.omaxian-prebuilt`
  binaries. v1.3.1 releases: omarchy-local-ai **0.18.0**, meeting-recorder,
  omareel and omawrite **0.7.8** are `apps-aa86863`; folio is `apps-28faf1b`;
  fantasi and flowtunes are `apps-99b69ff`; aether, cards, checkmate, hype,
  monologue, omacut, omaview and plain are `apps-8dd1b71`; omacalc and signed
  are `apps-93d0514`.
- **disktree 1.5.0** has no upstream binary (upstream `73bdbb3`).
  `scripts/prebuild-disktree.sh` builds it on the image host. The device
  does not compile it.
- OmaKeePick **0.1.10** (upstream `0620561`) ships a host-built `omakeepickd`.
  `bin/install` is replaced so the device never compiles it. `cargo` and
  `rustc` are not installed for that.

### Desktop and packages

- Codename Tato Shippuden: `VERSION_ID=0.4.0`, `VERSION_CODENAME=tato-shippuden`.
  ISO names `omaxian-{base,full}-0.4.0-tato-shippuden-amd64.iso`. The ISO9660
  volume id uses the short tag `TATO` so it stays within 32 characters
  (`OMAXIAN_0_4_0_TATO_BASE` / `OMAXIAN_0_4_0_TATO_FULL`).
- Strata **1.2.2** remains the default file manager. It was still the newest
  non-prerelease release on 2026-11-29.
- Linux **7.x** (`linux-image-amd64`) and Mesa stay on excalibur-backports,
  unpinned inside that suite, so the build takes whatever is current there.
- Removed: `ymuse`, `viewnior` (apt pin -1), Flatpak `com.github.neithern.g4music`.
- Kept as explicit installs: `heif-thumbnailer`, `qt6-image-formats-plugins`.
- `/etc/NetworkManager/conf.d/wifi-powersave-off.conf` sets `wifi.powersave = 2`.
- elogind drop-in `/etc/elogind/logind.conf.d/omaxian.conf`: `IdleAction=ignore`,
  `HandleLidSwitchExternalPower=ignore`. elogind reads `logind.conf.d`.

### Installer and live session

- The live session loads the shell's default plugins only. Community plugin
  trees are in `/usr/share/omaxian/community-plugins` and are not enabled in
  the home template.
- Calamares welcome: support → https://github.com/aozora/omaxian-os ,
  known issues → https://github.com/aozora/omaxian-os/issues .
- Applications page: Telegram and Discord are under **Internet applications**.
  Flatpak, AppImage and Extra apps rows show the short name (Telegram,
  LocalSend, Cursor). The `omaxian-pick:` marker is a hidden child.
- New **Community plugins** page. The `omaxianplugins` job enables the picks
  on the installed system's home template.
- Menu → Apps → Add optional apps launches `omaxian-optional-tui` (search,
  multi-select, installed state, Omarchy theme colors). Install still goes
  through `omaxian-optional`.

### Apt

- reprepro 5.3.1 refuses `Architectures: all`. The shipped sources entry asks
  for `amd64` and `all`, which made apt print
  `Skipping acquire of configured file 'main/binary-all/Packages' ... doesn't support architecture 'all'`.
- `scripts/publish-binary-all.py` writes `main/binary-all/Packages` (the
  Architecture: all stanzas) and adds `all` to Release. Those packages also
  stay in `binary-amd64`, so an amd64-only client still sees them.
- `scripts/sign-repo.sh` signs that Release with subkey
  `5CD4C2DB72E18C42DB59FD87F899ACD0AF4C4E75` from the local keyring. It does
  not generate a key and does not embed a throwaway keyring.
  `scripts/sign-repo.sh --export-public` writes the public keyring used by
  the image. A keyring whose uid says `DO NOT TRUST` is refused.

### Tests

Offline: `tests/test-tato-shippuden.sh` and the updated `tests/test-space-cat.sh`,
`tests/test-check-present.sh`, `tests/test-optional-flatpaks.sh`,
`tests/test-optional-appimages.sh`, `tests/test-omaxian-optional.sh`.
VM checks: `tools/diag/r20/media/`.
