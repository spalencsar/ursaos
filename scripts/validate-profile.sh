#!/usr/bin/env bash
# Validate the composed UrsaOS Taiga installer ISO profile and packages.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE_PROFILE="${ROOT}/archiso/profile"
TAIGA_DELTA="${ROOT}/archiso/taiga"
err=0

ok()  { echo "  OK  $*"; }
bad() { echo "  BAD $*"; err=1; }

taiga_profile="$(mktemp -d /tmp/ursaos-taiga-validate.XXXXXX)"
trap 'rm -rf "${taiga_profile}"' EXIT

cp -a "${BASE_PROFILE}/." "${taiga_profile}/"
while IFS= read -r package; do
  [[ -z "${package}" || "${package}" == \#* ]] && continue
  sed -i "/^${package}$/d" "${taiga_profile}/packages.x86_64"
done < "${TAIGA_DELTA}/packages.remove"
while IFS= read -r package; do
  [[ -z "${package}" || "${package}" == \#* ]] && continue
  printf '%s\n' "${package}" >> "${taiga_profile}/packages.x86_64"
done < "${TAIGA_DELTA}/packages.add"
sort -u -o "${taiga_profile}/packages.x86_64" "${taiga_profile}/packages.x86_64"

while IFS= read -r path; do
  [[ -z "${path}" || "${path}" == \#* ]] && continue
  rm -rf "${taiga_profile}/airootfs/${path}"
done < "${TAIGA_DELTA}/files.remove"
cp -a "${TAIGA_DELTA}/airootfs/." "${taiga_profile}/airootfs/"
sed -i \
  -e 's/^iso_name="ursaos"$/iso_name="ursaos-taiga"/' \
  -e "s/^bootmodes=('uefi.grub')\$/bootmodes=('uefi.systemd-boot')/" \
  "${taiga_profile}/profiledef.sh"
install -d "${taiga_profile}/efiboot/loader"
cp -a "${TAIGA_DELTA}/efiboot/." "${taiga_profile}/efiboot/"

echo "==> Validating UrsaOS Taiga profile"

for f in \
  profiledef.sh \
  packages.x86_64 \
  pacman.conf \
  efiboot/loader/loader.conf \
  efiboot/loader/entries/01-ursaos-taiga-de.conf \
  efiboot/loader/entries/02-ursaos-taiga-en.conf \
  efiboot/loader/entries/03-ursaos-taiga-console.conf; do
  [[ -f "${taiga_profile}/${f}" ]] && ok "${f}" || bad "missing: ${f}"
done

for p in \
  ursaos-keyring \
  ursaos-base \
  ursaos-update \
  ursaos-paru \
  ursaos-taiga-boot \
  ursaos-taiga-installer \
  ursaos-desktop-hyprland \
  ursaos-files \
  gum \
  base-devel \
  limine \
  snapper \
  snap-pac \
  hyprland \
  quickshell \
  greetd \
  cage \
  ursaos-greeter \
  fish \
  networkmanager; do
  grep -qxF "${p}" "${taiga_profile}/packages.x86_64" \
    && ok "pkg ${p}" || bad "pkg missing: ${p}"
done

for p in \
  ursaos-installer \
  ursaos-desktop-plasma \
  ursaos-plasma-theme \
  ursaos-desktop-niri \
  dms-shell-niri \
  ursaos-bearhub \
  ursaos-bearwave \
  grub \
  grub-btrfs \
  archinstall \
  calamares; do
  if grep -qxF "${p}" "${taiga_profile}/packages.x86_64"; then
    bad "legacy/excluded package present: ${p}"
  fi
done
ok "no legacy Plasma, Niri, Calamares, GRUB, BearHub or BearWave packages"

for conflict in \
  airootfs/etc/os-release \
  airootfs/etc/lsb-release \
  airootfs/etc/issue \
  airootfs/usr/lib/os-release \
  airootfs/usr/share/ursaos/branding; do
  [[ ! -e "${taiga_profile}/${conflict}" ]] \
    && ok "no conflict: ${conflict}" || bad "package-owned conflict: ${conflict}"
done

if grep -qxF "bootmodes=('uefi.systemd-boot')" "${taiga_profile}/profiledef.sh"; then
  ok "bootmodes=uefi.systemd-boot"
else
  bad "unexpected bootmodes in profiledef.sh"
fi

if [[ -L "${taiga_profile}/airootfs/etc/systemd/system/multi-user.target.wants/ursaos-taiga-installer.service" ]]; then
  ok "ursaos-taiga-installer.service enabled on tty1"
else
  bad "ursaos-taiga-installer.service not enabled"
fi

if [[ ! -e "${taiga_profile}/airootfs/etc/systemd/system/sysinit.target.wants/systemd-time-wait-sync.service" ]]; then
  ok "systemd-time-wait-sync disabled for offline boot"
else
  bad "systemd-time-wait-sync still enabled (will hang offline)"
fi

if grep -q 'etc/skel/.config/hypr/hyprland.lua' "${ROOT}/packages/pkgbuilds/ursaos-desktop-hyprland/PKGBUILD"; then
  ok "hyprland.lua staged into /etc/skel/.config/hypr/"
else
  bad "missing /etc/skel/.config/hypr/hyprland.lua in ursaos-desktop-hyprland"
fi

if grep -q 'BEGIN URSAOS_LOCAL_REPO' "${BASE_PROFILE}/pacman.conf"; then
  bad "archiso/profile/pacman.conf contains stale local repo block"
else
  ok "archiso/profile/pacman.conf is clean"
fi

echo
if [[ "${err}" -eq 0 ]]; then
  echo "Taiga profile looks good. Build with: sudo ./scripts/build-iso.sh"
  exit 0
else
  echo "Taiga profile has errors."
  exit 1
fi
