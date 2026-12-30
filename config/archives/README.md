# Third-party apt repositories

Declared here, never added silently by a hook or by a package:

- Google Chrome: official repository at dl.google.com. Signing key
  fingerprint EB4C 1BFD 4F04 2F6D DDCC EC91 7721 F63B D38B 4796.
- ONLYOFFICE: official repository at download.onlyoffice.com. Signing
  key fingerprint E09C A29F 6E17 8040 EF22 B409 8320 CA65 CB2D E8E5.

The `.key.chroot` files are the pinned public keys. The installed system
keeps these repositories so Chrome and ONLYOFFICE receive updates; that
is a deliberate product decision, documented in the top-level README.
