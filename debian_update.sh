#!/usr/bin/env bash

set -euo pipefail

echo ">> Starting system maintenance..."

# Use sudo only when not running as root
SUDO=""
if [[ $EUID -ne 0 ]]; then
    SUDO="sudo"
fi

$SUDO apt-get update
$SUDO apt-get full-upgrade -y
$SUDO apt-get autoremove --purge -y
$SUDO apt-get autoclean

# fastfetch is cosmetic: a failure here must never abort the maintenance
if ! command -v fastfetch &>/dev/null; then
    echo ">> Installing fastfetch via APT..."
    $SUDO apt-get install -y fastfetch || echo ">> fastfetch was not found in the current repos."
fi

if command -v fastfetch &>/dev/null; then
    fastfetch
fi

if [[ -f /var/run/reboot-required ]]; then
    echo ">> [WARNING] A reboot is required to apply kernel updates."

    # Only prompt when attached to a terminal (safe for cron/CI)
    if [[ -t 0 ]]; then
        read -r -p ">> Do you want to reboot now? (y/N) " response
        if [[ "${response:-}" =~ ^[Yy]$ ]]; then
            $SUDO reboot
        else
            echo ">> Please remember to reboot as soon as possible!"
        fi
    fi
fi
