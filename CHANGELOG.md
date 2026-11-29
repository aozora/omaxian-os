# Changelog

## 0.4.0 "Tato Shippuden" (Unreleased / draft)

Previous release: 0.3 "Space Cat".

ISO build, UEFI/BIOS install tests and apt signing run on devtwo after this
branch. This entry does not include those results.

### Shell and apps

- Pin Omaxian shell **v1.3.1** (`OMAXIAN_SHELL_REF`). The tag was not on
  `github.com/aozora/omaxian` when this draft was written
  (`OMAXIAN_SHELL_PIN_STATUS=pending-tag`, `OMAXIAN_SHELL_COMMIT` empty).
  `scripts/fetch-omaxian.sh` resolves `refs/tags/v1.3.1` when it is published.
- Every community app is installed from its sha256-pinned `.omaxian-prebuilt`
  binary (`scripts/build-community-apps.sh`). The image build does not compile
  them. The local-ai packaging version is taken from the v1.3.1 tree (the
  request named 0.16.1; the in-progress `cursor/v1.3.1-df0a` branch says
  v0.18.0 packaging). `scripts/check-shell-pins.sh` requires the pin and
  records that version.
- OmaKeePick **0.1.10** (`mirecad.omakeepick`) ships a pre-built `omakeepickd`.
  `scripts/prebuild-omakeepick.sh` uses the plugin's pin when the tag has one,
  otherwise builds the daemon on the image build host, and replaces `bin/install`
  so the installed system never compiles it. `cargo` and `rustc` are not
  installed for that.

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

Test results from the devtwo ISO build, UEFI install and BIOS install: _to be filled in._
