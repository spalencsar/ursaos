#!/usr/bin/env bash
# Run inside arch-chroot of a freshly pacstrapped root to turn it into UrsaOS.
# Usage (from live ISO, after pacstrap):
#   arch-chroot /mnt /path/to/ursaos-chroot-setup.sh
# Or copy this script into the new root first.
set -euo pipefail

die() { echo "error: $*" >&2; exit 1; }

[[ "$(id -u)" -eq 0 ]] || die "run as root (inside arch-chroot)"

echo "==> UrsaOS chroot setup"

# Hostname default
if [[ ! -s /etc/hostname ]] || grep -qxF 'archiso' /etc/hostname 2>/dev/null; then
  echo 'ursaos' > /etc/hostname
  echo "    hostname -> ursaos"
fi

# Timezone default if unset
if [[ ! -e /etc/localtime ]]; then
  ln -sf /usr/share/zoneinfo/UTC /etc/localtime
  echo "    timezone -> UTC (change with timedatectl)"
fi

# Locale stub
if [[ ! -f /etc/locale.conf ]]; then
  echo 'LANG=C.UTF-8' > /etc/locale.conf
fi

apply_branding_from_payload() {
  local src=/usr/share/ursaos/branding
  if [[ -x /usr/bin/ursaos-apply-branding ]]; then
    /usr/bin/ursaos-apply-branding
    return
  fi
  # Fallback if package not installed yet but payload exists
  if [[ -f "${src}/os-release" ]]; then
    install -Dm644 "${src}/os-release" /usr/lib/os-release
    ln -sfn ../usr/lib/os-release /etc/os-release
    [[ -f "${src}/issue" ]] && install -Dm644 "${src}/issue" /etc/issue
    [[ -f "${src}/lsb-release" ]] && install -Dm644 "${src}/lsb-release" /etc/lsb-release
  fi
}

# Prefer package if available via pacman
if pacman -Q ursaos-base &>/dev/null; then
  echo "    ursaos-base already installed"
  apply_branding_from_payload
elif [[ -f /var/cache/ursaos/ursaos-base.pkg.tar.zst ]]; then
  echo "    installing ursaos-base from /var/cache/ursaos/"
  pacman -U --noconfirm /var/cache/ursaos/ursaos-base.pkg.tar.zst
elif compgen -G '/root/ursaos-base-*.pkg.tar.zst' > /dev/null; then
  echo "    installing ursaos-base from /root/"
  pacman -U --noconfirm /root/ursaos-base-*.pkg.tar.zst
else
  echo "warning: ursaos-base package not found — applying branding payload only (if present)" >&2
  apply_branding_from_payload
fi

# Enable NetworkManager if present
if systemctl list-unit-files NetworkManager.service &>/dev/null; then
  systemctl enable NetworkManager.service
  echo "    enabled NetworkManager"
fi

echo
echo "==> Done. Check:  cat /etc/os-release"
echo "    Next: set root password, install bootloader, exit chroot, reboot."
