# Third-party apt repositories

Exactly one definition per repository at every stage: a second
definition with a different Signed-By makes apt refuse to read
any sources.

Timing, from live-build's chroot_archives: `config/archives/`
is applied and apt is updated before package-lists are
installed and before `includes.chroot_before_packages` are
copied, and live-build does not run another apt update after
copying those includes. A repository needed to install
packages must therefore be declared here, never seeded under
`includes.chroot_before_packages` (the packages would be
unlocatable). live-build installs `NAME.list.chroot` as
`/etc/apt/sources.list.d/NAME.list` and `NAME.key.chroot` as
`/etc/apt/trusted.gpg.d/NAME.key.chroot.gpg` (`.asc` if the
key is ASCII-armored), so a build list's `signed-by` must
point at that trusted.gpg.d path. After the hooks, the chroot
lists and keys are removed and the `.binary` ones installed
the same way.

- Google Chrome: build-only `.list.chroot` plus `.key.chroot`
  here, because its package creates its own runtime source on
  install.
- ONLYOFFICE: `.list.chroot` plus `.key.chroot` for the
  build only; there is deliberately no `.list.binary` or
  `.key.binary`. The runtime source and keyring ship
  together in `config/includes.chroot/`
  (`etc/apt/sources.list.d/onlyoffice-runtime.list` signed
  by `/etc/apt/keyrings/onlyoffice.gpg`), copied after
  packages and before hooks; the first hook drops the build
  list before its first apt call. The distinct runtime name
  is load-bearing: the archives swap after the hooks
  deletes `sources.list.d/onlyoffice.list` by name
  (basename of the `.list.chroot`) and the trusted.gpg.d
  build key, then runs apt update, which sees only the
  runtime definition with its keyring present. Earlier
  designs (`.list.binary` plus a keyring seeded via
  includes or installed by the finalize hook) failed in CI
  with the keyring missing at that swap. No third-party key
  stays globally trusted in trusted.gpg.d in the image.
- Free Download Manager: build-only `.list.chroot` plus
  `.key.chroot` here, like Chrome, because its package
  creates its own runtime source signed by
  `/usr/share/keyrings/freedownloadmanager.gpg`. The first
  hook drops the build list before its first apt call once
  that package source exists, and the finalize hook fails
  the build unless exactly one package-owned source ships.

Signing key fingerprints:

- Google Chrome (dl.google.com):
  EB4C 1BFD 4F04 2F6D DDCC EC91 7721 F63B D38B 4796
- ONLYOFFICE (download.onlyoffice.com):
  E09C A29F 6E17 8040 EF22 B409 8320 CA65 CB2D E8E5
- Free Download Manager (debrepo.freedownloadmanager.org):
  9E26 D714 4079 CC13 314D 0120 8332 1298 093B 2149
