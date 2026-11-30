#!/usr/bin/env bash
# install.sh - install arp-pin on the Ubuntu Server 22.04 target host
# Run from the folder containing arp-pin and arp-pin.conf:  sudo ./install.sh
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "Run with sudo" >&2; exit 1; }
cd "$(dirname "$0")"

echo "[1/4] Installing dependencies"
apt-get update -qq
apt-get install -y iputils-arping networkd-dispatcher openssh-client

echo "[2/4] Installing arp-pin script"
install -m 0755 -o root -g root arp-pin /usr/local/sbin/arp-pin

echo "[3/4] Installing config"
install -d -m 0755 /etc/arp-pin
if [[ -f /etc/arp-pin/arp-pin.conf ]]; then
    echo "      /etc/arp-pin/arp-pin.conf already exists - leaving it alone"
else
    install -m 0600 -o root -g root arp-pin.conf /etc/arp-pin/arp-pin.conf
    echo "      EDIT /etc/arp-pin/arp-pin.conf with the real router MAC before testing"
fi

echo "[4/4] Installing network hooks"
# networkd-dispatcher runs every executable in <state>.d/ when an interface
# enters that state, passing the interface name in $IFACE.
hook() {   # hook <state> <action>
    install -d -m 0755 "/etc/networkd-dispatcher/$1.d"
    # shellcheck disable=SC2016  # literal $IFACE is intended
    printf '#!/bin/sh\nexec /usr/local/sbin/arp-pin %s "$IFACE"\n' "$2" \
        > "/etc/networkd-dispatcher/$1.d/50-arp-pin"
    chmod 0755 "/etc/networkd-dispatcher/$1.d/50-arp-pin"
    chown root:root "/etc/networkd-dispatcher/$1.d/50-arp-pin"
}
hook routable   pin     # link up + IP + default route -> harden
hook off        unpin   # interface down              -> clean up
hook no-carrier unpin   # cable pulled / router reboot -> clean up

systemctl enable --now networkd-dispatcher

echo
echo "Done. Next: finish router SSH setup (see README), then test with:"
echo "  sudo networkctl reconfigure <iface>   &&   sudo arp-pin status"

