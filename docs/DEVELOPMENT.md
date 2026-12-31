# Development

Technical notes for building and maintaining Prototype Linux.
End users only need the top-level README.

## Design decisions

- Debian **trixie**, pinned. Never a floating `stable`.
- **Newest kernel from trixie-backports**, with matching firmware
  and microcode, pinned in `config/archives/backports-kernel.pref`.
  Everything else stays on trixie. Debian signs `linux-image-*`
  by default (the unsigned variant is `linux-image-*-unsigned`),
  so the backports kernel boots under Secure Boot through
  `shim-signed` and `grub-efi-amd64-signed`. The live and
  installed systems ship exactly one kernel: the
  `0950-single-kernel` hook purges any extra kernel and fails
  the build if more than one remains or it is not a backports
  kernel. The graphical installer boots its own trixie kernel
  from outside the squashfs; that kernel is only the installer's
  runtime and is never installed. There is no backports build of
  the installer to switch to: trixie-backports carries kernel
  module udebs, but no `installer-amd64` images, and live-build's
  `daily` installer is the next-release (testing/unstable)
  installer, whose udebs do not match a trixie live system.
- **UEFI only.** No BIOS/MBR boot. **Wayland only** Plasma session.
- **Maximum supported resolution everywhere, never a fixed
  one:** GRUB live menu `gfxmode=auto`/`gfxpayload=keep`,
  installed GRUB `GRUB_GFXMODE=auto` +
  `GRUB_GFXPAYLOAD_LINUX=keep`, Plymouth scales to the native
  KMS mode, and SDDM/KWin Wayland, KDE (kscreen) and the
  graphical installer use the monitor's native mode by
  default. Nothing pins a smaller resolution.
- **debian-installer, graphical mode only,** dark theme from the
  first screen, own banner, hostname `prototype`, firmware loaded
  without prompting, and security/updates/backports plus
  contrib/non-free kept enabled in the installed system.
  Partitioning is never preseeded destructively: no disk,
  method or write confirmation is preseeded. Only the guided
  recipe defaults to `atomic` (everything in one root
  partition plus the ESP; no separate /home), EFI partitioning
  is forced, grub installs also to the removable fallback path,
  and `GRUB_DISABLE_OS_PROBER=false` plus os-prober keep a
  Windows dual boot in the menu. Guided resize/free-space
  remains the dual-boot path; Windows is never erased without
  the user choosing whole-disk and confirming on screen.
  No root password is asked: `passwd/root-login false` skips
  the root account and the regular user created on screen is
  a sudoer; the preseed late_command then copies that user's
  password hash to root in the target shadow, so root's
  password is the same as the sudo user's. No password is
  preseeded in the repository. Trade-off, requested: root
  login is enabled with that shared password instead of
  staying locked as in a stock Debian sudo install.
- Lean KDE: no PIM/Akonadi, games, GIMP, LibreOffice, KDE Connect
  or Vault; Baloo indexing always disabled. Kate is the only
  text editor (in trixie `kwrite` hard-depends on `kate`, not
  the reverse).
- Chrome, ONLYOFFICE and Free Download Manager come from their
  official apt repositories with pinned signing keys, exactly
  one definition per repository at every stage: a second
  definition with a different `Signed-By` makes apt refuse to
  read any sources. Timing matters, per live-build's
  `chroot_archives`: `config/archives/` is applied and apt is
  updated before package-lists are installed and before
  `includes.chroot_before_packages` are copied, with no
  further apt update after those includes, so a repository
  needed to install packages must be declared in
  `config/archives/`, never seeded under
  `includes.chroot_before_packages`. live-build installs
  `NAME.key.chroot` as
  `/etc/apt/trusted.gpg.d/NAME.key.chroot.gpg`, and each build
  list's `signed-by` points there. Chrome is build-only
  (`.list.chroot` plus `.key.chroot`) because its package
  creates its own runtime source on install. ONLYOFFICE and
  FDM are one plain definition each (`NAME.list` plus
  `NAME.key`): live-build applies plain `.list`/`.key` in
  both stages, installing the key as
  `/etc/apt/trusted.gpg.d/NAME.key.gpg`, and never removes
  them, so apt sees one definition with one Signed-By
  everywhere. Split build/runtime definitions repeatedly
  failed in CI with Signed-By conflicts or a missing keyring
  at the archives swap, and neither package creates its own
  runtime source (FDM shipped with no source at all when
  declared build-only). Trade-off, accepted for these two
  only: their keys stay globally trusted in
  `trusted.gpg.d/` in the image, against the usual
  apt-secure(8) guidance. The live image carries five one-line sources
  (four Debian suites plus the installer pool) plus the three
  third-party sources; the installed system rewrites Debian as
  deb822 with `Signed-By` in the preseed and drops the pool,
  leaving seven sources. CI verifies the shipped squashfs
  with `scripts/verify-image.sh`, because a chroot hook runs
  before the binary archives are swapped in and cannot see
  the final state. The FDM Chrome extension
  (`ahmpjcflkgiildlgicmcieglgoilbfdp`) is preinstalled through
  Chrome's external-extension preferences file in
  `config/includes.chroot/opt/google/chrome/extensions/`, not a
  managed policy, so the browser does not show as managed.
  The FDM package ships its native host binary
  (`/opt/freedownloadmanager/wenativehost`) but no Chrome
  manifest, and the app only writes a per-user manifest after
  first run, so the system-wide manifest ships in
  `etc/opt/chrome/native-messaging-hosts/`; without it the
  extension cannot reach FDM in a fresh profile and downloads
  silently fall back to Chrome. The extension also only hands
  downloads to a running FDM, so the app autostarts hidden in
  the tray (`/opt/freedownloadmanager/fdm --hidden`, the
  package desktop entry's Exec plus its start-hidden flag)
  from the system-wide `etc/xdg/autostart/` entry, in the live
  session and the installed system alike; FDM is single
  instance, so opening it manually never duplicates it, and
  the user can disable the entry in KDE Autostart settings.
- The default KWallet is pre-created empty and password-less in
  the skel, generated by kwalletd itself; never hand-generate a
  replacement, the daemon rejects hand-built files. This avoids
  the creation wizard in the live session. Trade-off: secrets
  are only as protected as the user's files until the user sets
  a wallet password.
- Default applications ship in the system-wide
  `etc/xdg/mimeapps.list` (sysadmin level, below the user's
  own choices): `.deb` packages always open in Discover, with
  PeaZip's association for the Debian package types removed
  (PeaZip claims them as archives, which made FDM show an app
  chooser), and Chrome is the default browser for http, https
  and HTML.
- Chrome first run shows no terms, analytics or
  default-browser prompts, but the sign-in prompt stays. This
  is `initial_preferences` only (`require_eula: false`,
  metrics reporting on, make Chrome default and suppress the
  default-browser prompt; nothing suppresses sign-in),
  never a managed policy, so the browser does not show as
  managed and the user can still change every setting. No
  `skip_first_run_ui`: that would suppress sign-in too.
- Login (SDDM) and lock screen use the solid color `#313745`.
- Panel launchers, in order: Chrome, Dolphin, Discover,
  ONLYOFFICE. Desktop icons in the same spirit: Trash, Chrome,
  Discover, ONLYOFFICE, with the Desktop Folder settings from
  the reference screenshot (Top to Bottom, Align left, Manual,
  Folders first, icon size 2, Narrow labels, 2 text lines, no
  tooltips, folder preview popups, inline rename), all written
  by first-login. Window decoration is Graphite-dark, not the
  look-and-feel's Graphite-dark-round, re-applied after the
  theme reset. The panel is opaque by design: the theme hook
  copies the solid panel background over the translucent
  artwork, so no opacity mode shows through.
- No Emoji Selector and no GNOME-GTK-Theme-Setting in the app
  menu. The emoji picker is part of plasma-desktop and cannot
  be uninstalled alone, so a Hidden desktop override in
  /usr/local/share/applications shadows it and the skel
  disables its Meta+. shortcut. The GNOME entry came from the
  Graphite GTK theme install and never opened (missing
  PyGObject/Gtk4); the theme hook deletes it at the source.
- **No version number yet.** Prototype Linux has no version
  scheme, so `etc/os-release` carries no `VERSION`,
  `VERSION_ID` or `VERSION_CODENAME` (all optional in
  os-release(5)); About screens and fastfetch show just
  "Prototype Linux", never the Debian base version (13).
  The single switch for later is `PROTOTYPE_VERSION` in the
  Makefile, currently empty. When versioning starts, set
  that one value and wire it into every place a version
  would show: `VERSION`/`VERSION_ID` in
  `config/includes.chroot/etc/os-release` (KDE About,
  fastfetch and every os-release reader), the installer
  banner/preseed, the GRUB menu titles in
  `config/bootloaders/grub-pc/` and the ISO file name in
  CI. Until then `scripts/verify-image.sh` fails the build
  if a version creeps back into os-release.
- **One project link:** https://prototypelinux.pixelfucker.org
  is the only Prototype Linux site URL used anywhere
  (os-release `HOME_URL`, Chrome bookmark, README). The
  older prototypelinux.lucmsilva.com name pointed at the
  same site and must not come back; verify-image fails if
  it ships.

## Building

Make is the bootstrap. Do not call `lb` directly; the Makefile
selects the build channel, writes it where the hooks can read
it, and only then drives live-build.

Build on a Debian 13 (trixie) host:

```sh
sudo apt install live-build git ca-certificates make
git clone https://github.com/Prototype-Linux/distro
cd distro
sudo make nightly
```

Channels select the default wallpaper and nothing else. Plymouth
stays the normal Prototype Linux image on release and follows the
beta/alpha variant on those channels:

| Command        | Channel | Wallpaper              | Used for          |
| -------------- | ------- | ---------------------- | ----------------- |
| `make release` | release | Prototype Mountain     | stable releases   |
| `make nightly` | nightly | `1920x1080_beta.png`   | CI nightly builds |
| `make alpha`   | alpha   | `1920x1080_alpha.png`  | private builds    |

Other targets: `make check` lints the shell hooks, `make clean`
removes build artifacts and the generated channel file.

CI uses the same entry points: pushes to `main` and the
scheduled build run `make nightly`, version tags run
`make release`, and a manual dispatch can pick any channel.
CI caches bootstrap and packages, keyed by the package lists,
archives and `auto/config`. The chroot stage is never cached,
so hook/include changes always take effect. Pull requests
restore the cache but never save it.

Package installation inside the disposable build chroot uses
dpkg's `force-unsafe-io` (see
`config/includes.chroot_before_packages/`), removed by the
finalize hook before the ISO is assembled. No `LD_PRELOAD`
tricks: their loader warnings break maintainer scripts that
parse command output, such as `shim-signed`.

`auto/config` is the single source of truth for the image
configuration. Do not edit the generated `config/common`,
`config/bootstrap`, `config/chroot` or `config/binary` files
by hand; change `auto/config` and rebuild through Make.

The build produces `live-image-amd64.hybrid.iso`, a package
manifest and a contents list. CI publishes the ISO with a
SHA-256 checksum and the manifest as individual artifacts,
only from trusted builds, never from pull requests.

## Repository layout

Everything is a plain file, no submodules: `Makefile` is the
bootstrap, `auto/config` the image configuration,
`config/package-lists/` the package selection by role,
`config/archives/` the third-party apt repositories with
pinned keys, `config/hooks/` the five build-time hooks that cannot be
plain files (pinned theme/PeaZip fetches, state defaults,
single-kernel guarantee, finalize), `config/includes.chroot/` the
files shipped in the image including desktop defaults,
`config/includes.installer/` the debian-installer preseed and
banner, and `config/bootloaders/grub-pc/` the GRUB menu, theme
and splash that live-build also uses for EFI.


## Visible branding

User-visible identity is Prototype Linux everywhere obvious:
os-release (no version yet), GRUB distributor and menu, Plymouth,
SDDM, installer banner, issue/motd, fastfetch, welcome dialog,
hostname `prototype`, and the installed apt source file
`prototype.sources`. Debian stays only where it is technical and
honest: apt suite names and mirror URLs (trixie), package names,
`ID_LIKE=debian`, debian-installer internals and its texts,
`/etc/debian_version` from base-files, and build documentation.
Prototype is based on Debian and does not pretend otherwise.
