# Changelog

All notable changes to Omaxian OS are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.3] - 2026-11-27

Omaxian OS 0.3 "Space Cat" (round 19). The codename is unchanged from 0.2.1.
Base system: Devuan 6 Excalibur with excalibur-backports, sysvinit, eudev and
elogind. This is the merge of pull request #2,
`a3c5ec400e0c5ad87ceaa0d33b4bbf40994fa038`.

### Added

- Nine community apps, so both ISOs now ship 18 in every user's home, each from
  its sha256-pinned pre-built binary at Omaxian shell v1.2.4. New in 0.3:
  aether, cards, checkmate, fantasi, flowtunes, hype, omarchy-local-ai, omareel
  and omaview. flowtunes, fantasi and omarchy-local-ai come from the shell CI
  pin `apps-99b69ff`. omarchy-local-ai is a command-line engine; the image
  check requires its binary. The nine apps already in 0.2.1 stay: disktree,
  folio, monologue, omacalc, omacut, omarchy-meeting-recorder, omawrite, plain
  and signed.
- Sixteen community plugins, seeded into every home and enabled (bar widgets on
  the bar, other plugins in `shell.json`). The PulseAudio speaker calibrator is
  copied and left disabled; the session is PipeWire, and the two calibrators
  refuse to be enabled together.
- chezmoi 2.74.2, rustic 0.12.0 (upstream binary; rustic is not in Devuan
  Excalibur), MyGo Music 0.1.26, Typecase (commit `3119bed`, package
  `omaxian-typecase` `0~git3119bed-1`, Chromium app window), xsecurelock,
  shellcheck and slop.
- Chromium in the base image, as the Typecase runtime. The Podman stack
  (podman, crun, netavark, aardvark-dns, uidmap, passt) for omarchy-local-ai,
  plus subordinate uid and gid ranges so human users can run rootless Podman
  (live session, `adduser`, and the user Calamares creates). WebKitGTK for
  Aether and Qt Quick 3D for Checkmate.
- A fail-the-build missing-files check. `scripts/check-present.sh` runs from
  `build-rootfs.sh` `s_finalize` for both flavors and fails the rootfs when a
  must-have path is missing: `grub-install` and the BIOS and EFI GRUB modules,
  the Omaxian Plymouth theme and its default, LightDM and the greeter,
  quickshell, the Omaxian session and shell tree, Strata, ydotool, the live
  installer stack, and the 0.3 community-app set.
- A per-release package source list, `docs/package-sources-0.3.md`, generated
  2026-11-27 10:20 UTC. It lists 1,986 installed packages (the same apt set on
  both flavors; the full image also carries Flatpaks and `payload/`). Origins
  are inferred from a dpkg name and version listing, because apt lists were
  not available for this copy: `omaxian-*` to apt.omaxian.org, XLibre packages
  to the XLibre URI in `config/build.conf`, versions containing `~bpo13+` to
  excalibur-backports, and the rest to the Devuan excalibur family, with main,
  updates and security kept as one group.

### Changed

- Release version 0.2.1 to 0.3. `os-release` says `VERSION="0.3 (Space Cat)"`,
  `VERSION_ID=0.3`, `VERSION_CODENAME=space-cat`. GRUB, Plymouth and Calamares
  branding say 0.3 (`omaxian-branding` 0.3.2).
- Omaxian shell v1.2.2 to v1.2.4
  (`bdf53757b9916a631ac2f270a64f8f7fcc00d395`, tag `v1.2.4` on main).
  `omaxian-session` is 1.2.4-2. `/etc/omaxian-release` sets
  `OMAXIAN_SHELL="v1.2.4"`.
- Strata 1.2.0 to 1.2.2 (`omaxian-strata` 1.2.2-1). It stays the default file
  manager. The installer still offers Strata or Folio.
- OmaView is the default handler for the image and video types its desktop
  file claims. Audio types go to MyGo Music. OmaView refuses PDF, so document
  types are not associated with it.
- `linux-image-amd64` from excalibur-backports is 7.3.4-1~bpo13+1 (running
  7.3.4+deb13-amd64). 0.2.1 shipped 7.2.12-1~bpo13+1. `mesa-libgallium` from
  excalibur-backports is 26.1.6-1~bpo13+1.
- The image ships the published Omaxian archive key (primary
  `1D8DE9AD3AFA60790333639EF45C7450C45D49A0`, signing subkey
  `5CD4C2DB72E18C42DB59FD87F899ACD0AF4C4E75`). Omaxian packages in the image:
  `omaxian-base` 0.3, `omaxian-branding` 0.3.2, `omaxian-calamares-settings`
  0.3.1 (subordinate ids after install), `omaxian-firstboot` 0.3.0,
  `omaxian-fonts-nerd` 3.5.1-1, `omaxian-session` 1.2.4-2, `omaxian-strata`
  1.2.2-1, `omaxian-typecase` `0~git3119bed-1`, `omaxian-ydotool` 1.0.4-1.
  Installed package count is 1,986 (0.2.1 had 1,923).

### Removed

- vlc, imv and nsxiv. An apt pin of priority -1 keeps a Recommends from
  pulling them back. Image and video types open in OmaView. Audio types open
  in MyGo Music. viewnior remains installed.

### Fixed

- Folio's FileChooser portal service. The v1.2.4 Folio install wrote the
  image-build staging home into that dbus service. The build rewrites every
  staged file that embeds the staging path.
- omarchy-local-ai command links (`omaxian-session` 1.2.4-2). The pinned
  installer recorded the build-time home in those symlinks. They are rewritten
  to a target relative to the home, so the commands resolve on an installed
  system.

### Tests

Both the base ISO and the full ISO passed the live checks. The full ISO also
passed the installed check. The base ISO's install test was not run on this
rebuild.

### Downloads

- Base: <https://download.omaxian.org/releases/0.3/omaxian-base-0.3-space-cat-amd64.iso>
  (sha256 `a68c7a72a0ece8c747636b14b30529138c0f458f44af616d2edfc7fd0ac51550`,
  3,610,511,360 bytes)
- Full: <https://download.omaxian.org/releases/0.3/omaxian-full-0.3-space-cat-amd64.iso>
  (sha256 `74622811ae8a41d3bae66b87c6c8bb07e6335402d0a2bbe8410337cd0c16088c`,
  9,342,722,048 bytes)
- Checksums: <https://download.omaxian.org/releases/0.3/SHA256SUMS>

### Apt

<https://apt.omaxian.org> (`dists/excalibur`). `InRelease` is signed by subkey
`5CD4C2DB72E18C42DB59FD87F899ACD0AF4C4E75`.

## [0.2.1] - 2026-11-16

Omaxian OS 0.2.1 "Space Cat" (round 18), published 2026-11-16. Commit
`a311925307b72180c2b7c94a96c1e449caa65bfa`.

### Changed

- Release version 0.2 to 0.2.1, codename still "Space Cat". `os-release`
  `VERSION_ID` is 0.2.1. Branding strings say 0.2.1 (`omaxian-branding` 0.3.1).
  `omaxian-base` is 0.2.1.
- Omaxian shell v1.1.3 to v1.2.2
  (`b2e551e68dccbc76d6112a6318dffbc23dca1290`). `omaxian-session` is 1.2.2-1.
  `/etc/omaxian-release` sets `OMAXIAN_SHELL="v1.2.2"`.
- All nine community apps install from sha256-pinned pre-built binaries.
  Folio and Monologue come from the `apps-027bd66` pin, which includes Folio's
  Qt 6.8 band-drag fix. New runtime dependencies: `libglib2.0-0t64` and
  `libturbojpeg0`.
- The other 1,920 of 1,923 packages match 0.2, including `linux-image-amd64`
  7.2.12-1~bpo13+1, `xserver-xlibre` 1:7.8+5, `quickshell` 0.3.0-1~bpo13+1
  and `pipewire` 1.6.9-2~bpo13+1. `omaxian-calamares-settings` 0.3.0,
  `omaxian-firstboot` 0.3.0, `omaxian-strata` 1.2.0-1 and `omaxian-ydotool`
  1.0.4-1 are unchanged.

### Fixed

- Folio and Monologue load their QML on Qt 6.8. The earlier pinned binaries
  used Qt 6.9 properties (`Flickable.acceptedButtons`, `VideoOutput.mirrored`,
  `VideoOutput.endOfStreamPolicy`) and failed to load.

### Tests

The base ISO passed UEFI live, offline install (Strata by default, and Folio),
and installed checks, and it passed BIOS live checks. The full ISO passed
UEFI and BIOS live checks. The full ISO install was not completed; it was
skipped by decision. Real hardware, Secure Boot, a BIOS install, and online
first boot were outside this run.

### Downloads

- Base: <https://download.omaxian.org/releases/0.2.1/omaxian-base-0.2.1-space-cat-amd64.iso>
  (sha256 `c39a5e25a3a3d096b77d1fc29b1901b49832325b5002367374d1a5ddbda4ee22`,
  3,065,556,992 bytes)
- Full: <https://download.omaxian.org/releases/0.2.1/omaxian-full-0.2.1-space-cat-amd64.iso>
  (sha256 `0404e1d251f10af521bf2c78b6f2718be9e5ca22b68c71e453fa8c4ec2f4e543`,
  8,966,062,080 bytes)
- Checksums: <https://download.omaxian.org/releases/0.2.1/SHA256SUMS>

### Apt

<https://apt.omaxian.org> (`dists/excalibur`). `InRelease` is signed by subkey
`5CD4C2DB72E18C42DB59FD87F899ACD0AF4C4E75`. Packages published with 0.2.1:
`omaxian-base` 0.2.1, `omaxian-branding` 0.3.1, `omaxian-calamares-settings`
0.3.0, `omaxian-firstboot` 0.3.0, `omaxian-fonts-nerd` 3.5.1-1,
`omaxian-session` 1.2.2-1, `omaxian-strata` 1.2.0-1, `omaxian-ydotool` 1.0.4-1.

## [0.2] - 2026-11-15

Omaxian OS 0.2 "Space Cat" (round 17), published 2026-11-15. First release
under this codename. Publish commit
`17496b67e29d6219f22ec9352743e84c66a06de4`.

### Added

- Codename "Space Cat": `os-release` `VERSION="0.2 (Space Cat)"`,
  `VERSION_CODENAME=space-cat`.
- All nine community apps in every user's home, from Omaxian shell v1.1.3
  (`2ffd66d8d19d7278f6ef9fc8426fa2e27580c55e`): disktree, folio, monologue,
  omacalc, omacut, omarchy-meeting-recorder, omawrite, plain and signed.
  Community plugins stay opt-in.
- An installer File manager page. The choice is Strata (default) or Folio.
  Both stay installed. Super+Shift+F opens the one recorded in
  `/etc/omaxian/file-manager` and the user's `inode/directory` handler.
- OnlyOffice `~/.config/onlyoffice/DesktopEditors.conf` with
  `[General] titlebar=system` for every user.
- Hardware support without systemd: sysvinit scripts for thermald (Intel CPUs,
  skipped in VMs), iio-sensor-proxy, switcheroo-control (two or more GPUs) and
  bolt (Thunderbolt present), each a no-op without the hardware; a udev rule
  that runs `ipp-usb udev -bg`; firmware-nonfree from excalibur-backports,
  pinned by name; GRUB per-model kernel options from SMBIOS (the first entry,
  Dell XPS 13 DX13260 SKU 0E53, gets `xe.enable_panel_replay=0`);
  `kernel.unprivileged_bpf_disabled=1`, with user namespaces left on.

### Changed

- `omaxian-base` 0.2.0, `omaxian-branding` 0.3.0, `omaxian-calamares-settings`
  0.3.0, `omaxian-firstboot` 0.3.0, `omaxian-session` 1.1.3-1. `omaxian-strata`
  stays 1.2.0-1, `omaxian-fonts-nerd` 3.5.1-1 and `omaxian-ydotool` 1.0.4-1.
  `linux-image-amd64` is 7.2.12-1~bpo13+1. The image has 1,923 packages.
  Rebuilt on the Devuan Excalibur and backports indexes of 2026-11-15.

### Removed

- The XFCE desktop and Thunar (task manager, whisker menu, notifyd, mousepad,
  ristretto, xfce4-terminal and the panel plugins go with them).
  xfce4-power-manager and xfconf stay, because the Omaxian shell runs them.

### Fixed

- `keep-manual` holds packages outside the installer stack when Calamares
  removes the live packages. On the previous image that removal took fdisk,
  switcheroo-control, uuid-runtime and media-player-info.

### Tests

Base and full UEFI live sessions, offline installs (Strata by default, and
Folio on both ISOs) and installed checks passed. BIOS live checks passed for
base and full. BIOS install, real hardware, Secure Boot and online first boot
were outside this run.

### Downloads

- Base: <https://download.omaxian.org/releases/0.2/omaxian-base-0.2-space-cat-amd64.iso>
  (sha256 `45aeaef9ef2884c9932edd8407879786c2910b3ea5576f1a51dbd0e626c2b590`,
  3,065,659,392 bytes)
- Full: <https://download.omaxian.org/releases/0.2/omaxian-full-0.2-space-cat-amd64.iso>
  (sha256 `d0437b326d8f484cf4e0745b29d9608adcbdf0eec059d8f74d0551f5f366f5d8`,
  8,967,221,248 bytes)
- Checksums: <https://download.omaxian.org/releases/0.2/SHA256SUMS>

### Apt

<https://apt.omaxian.org> (`dists/excalibur`). `InRelease` is signed by subkey
`5CD4C2DB72E18C42DB59FD87F899ACD0AF4C4E75`. Packages published with 0.2:
`omaxian-base` 0.2.0, `omaxian-branding` 0.3.0, `omaxian-calamares-settings`
0.3.0, `omaxian-firstboot` 0.3.0, `omaxian-fonts-nerd` 3.5.1-1,
`omaxian-session` 1.1.3-1, `omaxian-strata` 1.2.0-1, `omaxian-ydotool` 1.0.4-1.

[0.3]: https://github.com/aozora/omaxian-os/commit/a3c5ec400e0c5ad87ceaa0d33b4bbf40994fa038
[0.2.1]: https://github.com/aozora/omaxian-os/commit/a311925307b72180c2b7c94a96c1e449caa65bfa
[0.2]: https://github.com/aozora/omaxian-os/commit/17496b67e29d6219f22ec9352743e84c66a06de4
