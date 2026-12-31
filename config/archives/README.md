# Third-party apt repositories

Exactly one definition per repository at every stage: a second
definition with a different Signed-By makes apt refuse to read
any sources. The full rationale (live-build timing, plain vs
`.chroot` definitions, the trusted.gpg.d trade-off accepted
for ONLYOFFICE and FDM) is in docs/DEVELOPMENT.md, "Design
decisions". Do not split a definition into build/runtime
halves: that repeatedly failed in CI.

Signing key fingerprints:

- Google Chrome (dl.google.com):
  EB4C 1BFD 4F04 2F6D DDCC EC91 7721 F63B D38B 4796
- ONLYOFFICE (download.onlyoffice.com):
  E09C A29F 6E17 8040 EF22 B409 8320 CA65 CB2D E8E5
- Free Download Manager (debrepo.freedownloadmanager.org):
  9E26 D714 4079 CC13 314D 0120 8332 1298 093B 2149
