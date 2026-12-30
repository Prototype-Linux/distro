#!/bin/sh
# Live session only: password is always "live" and SDDM logs the
# live user in automatically. Written at boot by live-config so an
# installed system never inherits autologin or the live password.
set -e
if id user >/dev/null 2>&1; then
    echo "user:live" | chpasswd
fi
mkdir -p /etc/sddm.conf.d
cat > /etc/sddm.conf.d/20-autologin.conf <<'AUTOLOGIN'
[Autologin]
User=user
Session=plasma.desktop
Relogin=false
AUTOLOGIN
