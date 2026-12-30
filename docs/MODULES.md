# Repository modules

Prototype Linux stays modular, but shallow: no nested submodules.

## Plain files in this repository

- `Makefile` - the bootstrap. Every build, local or CI, starts here;
  it selects the channel (release, nightly, alpha) and drives
  live-build. Never call `lb` directly.
- `auto/config` - the single source of truth for the image.
- `config/package-lists/` - package selection, split by role.
- `config/archives/` - third-party apt repositories (Chrome, ONLYOFFICE)
  with their pinned signing keys.
- `config/hooks/` - build-time hooks. Theme sources are fetched at
  pinned commits by the hook, not vendored and not submodules, so a
  theme update is a one-line commit change that CI can verify.
- `config/includes.chroot/` - files shipped in the image, including the
  `/etc/skel` desktop defaults.
- `config/includes.installer/` - debian-installer preseed.
- `.github/` - CI and dependency automation.

## Submodules (separate repositories)

These keep their own repositories and are referenced as submodules when
they land, never nested inside another submodule:

- `assets/` - wallpapers, Plymouth theme and other artwork.

Submodule pointers are bumped automatically: Dependabot opens a pull
request when a submodule repository moves, and CI must pass before the
bump is merged. See `.github/dependabot.yml`.
