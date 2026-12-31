#!/bin/sh
# Verify shipped apt sources in the final squashfs: the only
# place that sees the end state (a chroot hook runs before
# live-build swaps chroot archives for binary ones).
# Live image: 4 Debian suites + installer pool in sources.list,
# Chrome/ONLYOFFICE/FDM as deb822 .sources with own keyrings.
# Installed system: preseed rewrites Debian as deb822 and drops
# the pool, leaving seven sources.
set -e
SQUASHFS="${1:-binary/live/filesystem.squashfs}"
test -f "$SQUASHFS"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
unsquashfs -quiet -dest "$WORK/root" "$SQUASHFS" \
    etc/apt etc/dpkg/dpkg.cfg.d >/dev/null
APT="$WORK/root/etc/apt"
fail() { echo "ERROR: $1" >&2; exit 1; }

for suite in trixie trixie-security trixie-updates trixie-backports; do
    grep -q "^deb .* ${suite} " "$APT/sources.list" \
        || fail "Debian suite ${suite} missing"
done
grep -q 'file:/run/live/medium' "$APT/sources.list" \
    || fail "installer pool source missing"
count="$(grep -c '^deb ' "$APT/sources.list")"
[ "$count" -eq 5 ] || fail "expected 5 one-line sources, found $count"

for name in google-chrome onlyoffice freedownloadmanager; do
    test -f "$APT/sources.list.d/${name}.sources" \
        || fail "${name}.sources missing"
    test ! -e "$APT/sources.list.d/${name}.list" \
        || fail "duplicate ${name}.list shipped"
done
for name in onlyoffice freedownloadmanager; do
    test -f "$APT/keyrings/${name}.gpg" || fail "${name} keyring missing"
    grep -q "Signed-By: /etc/apt/keyrings/${name}.gpg" \
        "$APT/sources.list.d/${name}.sources" \
        || fail "${name} not signed by its own keyring"
    # Third-party keys must never be globally trusted.
    test ! -e "$APT/trusted.gpg.d/${name}.key.gpg" \
        || fail "${name} key in trusted.gpg.d"
done
test -f "$APT/preferences.d/backports-kernel.pref" \
    || fail "backports kernel pin missing from image"
if grep -rq '^deb cdrom:' "$APT/"; then
    fail "cdrom apt source shipped"
fi
test ! -e "$WORK/root/etc/dpkg/dpkg.cfg.d/99-prototype-build-unsafe-io" \
    || fail "build accelerator shipped"
echo "image sources ok: 5 one-line (Debian + pool) + 3 deb822"
