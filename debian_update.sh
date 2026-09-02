#!/usr/bin/env bash

set -e

echo ">>Starting system maintenance..."

# Define sudo wrapper if not running as root
SUDO=""

if [[ $EUID -ne 0 ]]; then
    SUDO="sudo"
fi

$SUDO apt update && $SUDO apt full-upgrade -y
$SUDO apt autoremove --purge -y && $SUDO apt autoremove && $SUDO apt autoclean

if ! command -v fastfetch &>/dev/null; then
    echo ">> Installing fastfetch via APT..."
    $SUDO apt install -y fastfetch || echo ">> Fastfetch was not found in the current repos."
fi

fastfetch

if [ -f /var/run/reboot-required ]; then
    echo ">> [WARNING] A reboot is required to apply kernel updates."
    red -r -p ">>Do you want to reboot now? (y/N) " response

    if [[ "$response" =~ ^[Yy]$ ]]; then
        $SUDO reboot
    else
        echo "Please remember to reboot as soon as possible!"
    fi
fi
