#!/bin/sh
# First-login desktop setup, in the documented order:
# 1. Apply the global theme WITH its desktop and window layout
#    (plasma-apply-lookandfeel --resetLayout, KDE Plasma docs).
# 2. Only then re-apply Prototype customizations the layout reset
#    would overwrite: Tela-nord icons, wallpaper, panel geometry.
# Runs once per user via the skel autostart entry, then removes it.
set -e

plasma-apply-lookandfeel --apply com.github.vinceliuice.Graphite-nord-dark --resetLayout || true

# Icons after the global theme, or the theme's icon choice wins.
if [ -x /usr/lib/plasma-changeicons ]; then
    /usr/lib/plasma-changeicons Tela-nord || true
else
    kwriteconfig6 --file kdeglobals --group Icons --key Theme Tela-nord || true
fi

# Wallpaper after the layout reset, which restores the theme default.
plasma-apply-wallpaperimage /usr/share/wallpapers/PrototypeLinux/contents/images/1920x1080.png || true

# Panel: 40px, opaque, not floating. plasmashellrc is the documented
# store; the evaluateScript call applies it to the running shell.
kwriteconfig6 --file plasmashellrc --group PlasmaViews --group "Panel 1" --key thickness 40 || true
kwriteconfig6 --file plasmashellrc --group PlasmaViews --group "Panel 1" --key floating 0 || true
kwriteconfig6 --file plasmashellrc --group PlasmaViews --group "Panel 1" --key panelOpacity 1 || true
qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript '
for (const panel of panels()) {
    panel.height = 40;
    panel.floating = false;
    panel.opacity = "opaque";
}' || true

rm -f "$HOME/.config/autostart/prototype-first-login.desktop"
