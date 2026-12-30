# Prototype Linux

A Debian 13 (trixie) based distribution with KDE Plasma, made for people
switching from Windows: a familiar bottom panel, a searchable menu and
double-click installers, on a stable Debian base.

## Design decisions

- Debian **trixie**, pinned. Never a floating `stable`.
- **UEFI only.** No BIOS/MBR boot (no `grub-pc`, no syslinux).
- **Wayland only** Plasma session.
- **debian-installer, graphical mode only.**
- English by default, Brazilian Portuguese included.
- Lean KDE: Plasma, SDDM, Dolphin, Konsole, Discover with Flatpak,
  NetworkManager, Bluetooth, PipeWire, printing and Partition Manager.
  No PIM/Akonadi, no games, no GIMP, no LibreOffice, no KDE Connect,
  no Vault, and Baloo is always removed.
- Applications: Google Chrome, ONLYOFFICE, GDebi, VLC and KWrite.
  Chrome and ONLYOFFICE come from their official apt repositories,
  declared in `config/archives/` with pinned signing keys.

## Building

Make is the bootstrap for everything. Do not call `lb` directly;
the Makefile selects the build channel, writes it where the hooks can
read it, and only then drives live-build.

Build on a Debian 13 (trixie) host:

```sh
sudo apt install live-build git ca-certificates make
git clone https://github.com/Prototype-Linux/distro
cd distro
sudo make nightly
```

Channels select the default wallpaper variant and nothing else:

| Command        | Channel | Wallpaper              | Used for              |
| -------------- | ------- | ---------------------- | --------------------- |
| `make release` | release | `1920x1080.png`        | stable releases       |
| `make nightly` | nightly | `1920x1080_beta.png`   | CI nightly builds     |

Other targets: `make check` lints the shell hooks, `make clean`
removes build artifacts and the generated channel file.

CI uses the same entry points: pushes to `main` and the scheduled
build run `make nightly`, version tags run `make release`, and a
manual dispatch can pick any channel.

`auto/config` is the single source of truth for the image configuration.
Do not edit the generated `config/common`, `config/bootstrap`,
`config/chroot` or `config/binary` files by hand; change `auto/config`
and rebuild through Make.

The build produces `live-image-amd64.hybrid.iso`, a package manifest
(`live-image-amd64.packages`) and a contents list. CI publishes the ISO
with a SHA-256 checksum and the manifest.

## Repository layout

See [docs/MODULES.md](docs/MODULES.md) for what stays modular and what
is a plain file in this repository.

## License

BSD-3-Clause. See [LICENSE](LICENSE).
