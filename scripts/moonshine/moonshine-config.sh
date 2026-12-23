#!/usr/bin/env bash
# Runs as the moonshine@ unit's user before each start (sobarch-moonshine.conf):
# gives a first start Moonshine's default config, and adds sobarch's Hyprland
# Desktop app to the config if it isn't there.

set -eu

conf="$HOME/.config/moonshine/config.toml"

if [ ! -e "$conf" ]; then
    mkdir -p "${conf%/*}"
    cp /usr/share/sobarch/moonshine/config.toml "$conf"
fi

grep -q 'hypr/remote.lua' "$conf" && exit 0

cat >>"$conf" <<APP

[[application]]
title = "Hyprland Desktop"
command = ["/usr/bin/start-hyprland", "--", "-c", "$HOME/.config/hypr/remote.lua"]
env = { LD_PRELOAD = "/usr/lib/sobarch/aq-clamp.so" }
stderr = "journal"
APP
