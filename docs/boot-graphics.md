# Boot screen graphics

This repo holds no boot screen images. They are generated when the
`omaxian-branding` package is built, from logos and wallpapers in the upstream
Omaxian shell repo. This repo holds the generator scripts and theme layouts.

## Pipeline

```
aozora/omaxian (logos, wallpapers, font)
  └─ scripts/fetch-omaxian.sh   -> build/src/omaxian/
       └─ gen-assets.sh + gen-images.py
            -> build/pkg/omaxian-branding/omaxian-branding/assets/
                 └─ omaxian-branding .deb -> /usr/share/{grub,plymouth}/themes/omaxian/
```

Everything under `build/` is gitignored.

## Source artwork

The repo URL, ref (`OMAXIAN_SHELL_REF`) and commit pin (`OMAXIAN_SHELL_COMMIT`)
are set in [config/build.conf](../config/build.conf).

Paths below are relative to `build/src/omaxian/`.

| Source file | Used for |
|---|---|
| `logo.svg` | GRUB logo (128 px wide), Plymouth logo (256 px wide) |
| `wordmark.svg` | Plymouth wordmark (360 px wide), installer artwork |

Both exist in this form since shell v1.3.3; the build stops on an older shell.
| `omaxian-wallpapers/1920x1080/wallpaper-v1-nebula-ridge-1920x1080.png` | GRUB background |
| `omaxian/.local/share/fonts/JetBrains-Mono-Nerd-Font-Complete.ttf` | GRUB fonts; DejaVu Sans if this file is missing |

## Files in this repo

All under [packages/omaxian-branding/](../packages/omaxian-branding/).

| File | Role |
|---|---|
| [tools/gen-assets.sh](../packages/omaxian-branding/tools/gen-assets.sh) | Renders the SVG logos, picks the wallpaper, builds the GRUB fonts, copies the theme files |
| [tools/gen-images.py](../packages/omaxian-branding/tools/gen-images.py) | Makes the derived images listed below |
| [files-static/grub-theme.txt](../packages/omaxian-branding/files-static/grub-theme.txt) | GRUB layout: logo, title, boot menu, countdown |
| [files-static/omaxian.script](../packages/omaxian-branding/files-static/omaxian.script) | Plymouth layout and behaviour: background gradient, logo pulse, progress bar, disk password screen, messages |
| [files-static/omaxian.plymouth](../packages/omaxian-branding/files-static/omaxian.plymouth) | Plymouth theme descriptor |
| [files/etc/default/grub.d/omaxian-theme.cfg](../packages/omaxian-branding/files/etc/default/grub.d/omaxian-theme.cfg) | Selects the theme and background on installed systems |

The same two scripts also produce the login screen background, desktop
wallpapers and installer (Calamares) branding, so a change to a shared logo or
wallpaper shows up there too.

## Generated files

### GRUB (`/usr/share/grub/themes/omaxian/`)

| File | Made from |
|---|---|
| `background.png` | Wallpaper resized to 1920x1080, brightness 45% |
| `logo.png` | Logo, 128 px |
| `select_*.png` | Solid teal tiles for the menu selection box, drawn in code |
| `omaxian-16.pf2`, `omaxian-24.pf2` | Converted with `grub-mkfont` |
| `theme.txt` | Copy of `grub-theme.txt` |

### Plymouth (`/usr/share/plymouth/themes/omaxian/`)

| File | Made from |
|---|---|
| `logo.png` | Logo, 256 px |
| `wordmark.png` | Wordmark, 360 px wide |
| `progress-bg.png`, `progress-fg.png` | 320x4 bars, drawn in code |
| `entry.png`, `lock.png`, `bullet.png` | Password box, its padlock and dots, drawn in code |
| `omaxian.plymouth`, `omaxian.script` | Copies from `files-static/` |

The `@VERSION@` and `@CODENAME@` placeholders in `omaxian.script` and
`theme.txt` are filled in by
[scripts/build-packages.sh](../scripts/build-packages.sh) from
`OMAXIAN_VERSION` and `OMAXIAN_CODENAME`.

## Where the themes are used

- **Installed system:** the
  [postinst](../packages/omaxian-branding/debian/omaxian-branding.postinst)
  copies the GRUB theme to `/boot/grub/themes/omaxian/`, sets the Plymouth
  theme, rebuilds the initramfs and runs `update-grub`.
- **Live ISO:** [scripts/build-iso.sh](../scripts/build-iso.sh) copies the GRUB
  theme from the root filesystem onto the image and writes its own `grub.cfg`.
  The "safe graphics" and "verbose boot" entries do not pass `splash`.

## Changing the graphics

**Layout, colours, dimming, generated shapes:** edit the files in
`packages/omaxian-branding/`, then rebuild the package:

```sh
scripts/build-packages.sh omaxian-branding
```

The accent and background colours are repeated in `gen-images.py`,
`grub-theme.txt` and `omaxian.script`. Plymouth takes colours as fractions from
0 to 1 instead of hex. Change all three files together.

**Logos or wallpaper:** these belong to the upstream repo.

- For a quick local preview, edit the files in `build/src/omaxian/` and rebuild
  the package. These edits are temporary: the directory is deleted and fetched
  again when the ref or commit pin no longer matches.
- To keep a change, commit it to `main` in the upstream repo, then update
  `OMAXIAN_SHELL_REF` and `OMAXIAN_SHELL_COMMIT` in `config/build.conf` and run
  `scripts/fetch-omaxian.sh`. The upstream `version` file must equal the ref. If
  a tag with that name exists, it must point to the pinned commit.
- To fetch from a local clone, set `OMAXIAN_LOCAL_SRC=/path/to/omaxian` when
  running `fetch-omaxian.sh`. Only committed changes are picked up, the same ref
  and pin rules apply, and nothing is refetched while the existing copy still
  matches them.

The package build fetches the source only if `build/src/omaxian/` is missing, so
run `scripts/fetch-omaxian.sh` yourself after changing the ref or pin.
