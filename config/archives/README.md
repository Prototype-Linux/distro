# Third-party apt repositories

Exactly one definition per repository at every stage: a second
definition with a different Signed-By makes apt refuse to read
any sources.

- Google Chrome: build-only `.list.chroot` plus `.key.chroot`
  here, because its package creates its own runtime source on
  install. live-build copies the key and runs apt update when
  applying `config/archives/`, before
  `includes.chroot_before_packages` are copied, so an archives
  list must never point at a keyring seeded there.
- ONLYOFFICE and Free Download Manager: source plus keyring
  together under `config/includes.chroot_before_packages/`
  (ONLYOFFICE as deb822 `.sources`, FDM as `.list` signed by
  `/usr/share/keyrings/freedownloadmanager.gpg`, the keyring
  its package uses). They appear only after the archives apt
  update, in time for the package-lists update. If the FDM
  package creates its own source on install, the finalize
  hook drops the seeded one so exactly one definition ships.

Signing key fingerprints:

- Google Chrome (dl.google.com):
  EB4C 1BFD 4F04 2F6D DDCC EC91 7721 F63B D38B 4796
- ONLYOFFICE (download.onlyoffice.com):
  E09C A29F 6E17 8040 EF22 B409 8320 CA65 CB2D E8E5
- Free Download Manager (debrepo.freedownloadmanager.org):
  9E26 D714 4079 CC13 314D 0120 8332 1298 093B 2149
