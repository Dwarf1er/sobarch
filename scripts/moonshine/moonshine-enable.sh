#!/usr/bin/env bash
# Starts Moonshine now and at every boot for the machine's user, with
# lingering so it runs before anyone logs in. Skipped when there isn't
# exactly one user account: two Moonshines would want the same ports.

set -euo pipefail

mapfile -t users < <(awk -F: '$3 >= 1000 && $3 < 60000 && $7 !~ /(nologin|false)$/ { print $1 }' /etc/passwd)
if ((${#users[@]} != 1)); then
    echo "sobarch: ${#users[@]} user accounts, not starting Moonshine at boot; see the Remote Access docs." >&2
    exit 0
fi
user="${users[0]}"

systemctl enable "moonshine@$user.service"
if [ ! -d /run/systemd/system ] || systemd-detect-virt -q --chroot; then
    mkdir -p /var/lib/systemd/linger
    touch "/var/lib/systemd/linger/$user"
    exit 0
fi
loginctl enable-linger "$user"
systemctl start "moonshine@$user.service"
