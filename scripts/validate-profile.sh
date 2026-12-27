#!/usr/bin/env bash
# Compose and sanity-check the legacy Plasma Beta 3 maintenance profile.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE_PROFILE="${ROOT}/archiso/profile"
PLASMA_PROFILE="${ROOT}/archiso/plasma"
PROFILE="$(mktemp -d /tmp/ursaos-validate.XXXXXX)"
trap 'rm -rf "${PROFILE}"' EXIT
err=0
ok() { echo "  OK  $*"; }
bad() { echo "  ERR $*"; err=1; }

echo "==> Validating composed Plasma profile"

cp -a "${BASE_PROFILE}/." "${PROFILE}/"
while IFS= read -r package; do
  [[ -z "${package}" || "${package}" == \#* ]] && continue
  sed -i "/^${package}$/d" "${PROFILE}/packages.x86_64"
done < "${PLASMA_PROFILE}/packages.remove"
cat "${PLASMA_PROFILE}/packages.add" >> "${PROFILE}/packages.x86_64"
sort -u -o "${PROFILE}/packages.x86_64" "${PROFILE}/packages.x86_64"
while IFS= read -r path; do
  [[ -z "${path}" || "${path}" == \#* ]] && continue
  rm -rf "${PROFILE}/airootfs/${path}"
done < "${PLASMA_PROFILE}/files.remove"
cp -a "${PLASMA_PROFILE}/airootfs/." "${PROFILE}/airootfs/"
ln -sfn /usr/lib/systemd/system/sddm.service \
  "${PROFILE}/airootfs/etc/systemd/system/display-manager.service"
# shellcheck disable=SC1091
source "${PLASMA_PROFILE}/profiledef.sh"
apply_ursaos_plasma_profile
sed -i \
  -e 's/^iso_name="ursaos"$/iso_name="ursaos-plasma"/' \
  -e 's/^iso_application="UrsaOS Try & Install Live ISO"$/iso_application="UrsaOS Plasma Try & Install Live ISO"/' \
  "${PROFILE}/profiledef.sh"

for f in profiledef.sh packages.x86_64 pacman.conf \
         grub/grub.cfg \
         grub/loopback.cfg \
         airootfs/etc/hostname \
         airootfs/etc/passwd \
         airootfs/etc/shadow \
         airootfs/etc/mkinitcpio.conf.d/archiso.conf \
         airootfs/etc/mkinitcpio.d/linux.preset \
         airootfs/etc/sudoers.d/10-ursaos-live \
         airootfs/etc/systemd/system/ursaos-live-setup.service \
         airootfs/etc/sddm.conf.d/90-ursaos-live-autologin.conf \
         airootfs/usr/local/bin/ursaos-install-base \
         airootfs/usr/local/lib/ursaos/prepare-live-user \
         airootfs/usr/share/ursaos/archinstall/config.json \
         airootfs/usr/share/ursaos/archinstall/ursaos_profile.py \
         packages/pkgbuilds/ursaos-base/os-release; do
  # packages path is under ROOT not PROFILE
  if [[ "${f}" == packages/* ]]; then
    [[ -e "${ROOT}/${f}" ]] && ok "$f" || bad "missing $f"
  else
    [[ -e "${PROFILE}/${f}" ]] && ok "$f" || bad "missing $f"
  fi
done

iso_name="$(grep -E '^iso_name=' "${PROFILE}/profiledef.sh" | head -1 | cut -d= -f2- | tr -d '"')"
install_dir="$(grep -E '^install_dir=' "${PROFILE}/profiledef.sh" | head -1 | cut -d= -f2- | tr -d '"')"

[[ "${iso_name}" == "ursaos-plasma" ]] && ok "iso_name=ursaos-plasma" || bad "iso_name=${iso_name:-unset}"
[[ "${install_dir}" == "ursaos" ]] && ok "install_dir=ursaos" || bad "install_dir=${install_dir:-unset}"

if grep -q "bootmodes=('uefi.grub')" "${PROFILE}/profiledef.sh" \
  && ! grep -q 'bios\.' "${PROFILE}/profiledef.sh" \
  && [[ ! -e "${PROFILE}/syslinux" ]] \
  && ! grep -qxF 'syslinux' "${PROFILE}/packages.x86_64" \
  && ! grep -qxF 'memtest86+' "${PROFILE}/packages.x86_64"; then
  ok "live image is UEFI-GRUB only; BIOS/Syslinux payload is absent"
else
  bad "legacy BIOS/Syslinux support is still present"
fi

if ! grep -q '^HOOKS=.*memdisk' \
  "${PROFILE}/airootfs/etc/mkinitcpio.conf.d/archiso.conf"; then
  ok "UEFI live initramfs does not require the legacy Syslinux memdisk hook"
else
  bad "UEFI live initramfs still requires memdiskfind from Syslinux"
fi

if grep -q '^ID=ursaos' "${ROOT}/packages/pkgbuilds/ursaos-base/os-release"; then
  ok "package branding ID=ursaos"
else
  bad "package branding missing ID=ursaos"
fi

# Must NOT ship package-owned paths in the overlay (conflicts during pacstrap)
for badpath in \
  etc/os-release \
  etc/lsb-release \
  etc/issue \
  etc/greetd/config.toml \
  usr/lib/os-release \
  usr/share/ursaos/branding \
  usr/bin/ursaos-apply-branding \
  usr/share/libalpm/hooks/00-ursaos-branding.hook; do
  if [[ -e "${PROFILE}/airootfs/${badpath}" ]]; then
    bad "conflicting overlay path airootfs/${badpath} (owned by packages)"
  else
    ok "no conflict: airootfs/${badpath}"
  fi
done

if grep -qxF 'ursaos-live' "${PROFILE}/airootfs/etc/hostname"; then
  ok "hostname=ursaos-live"
else
  bad "hostname not ursaos-live"
fi

if grep -qxF 'ursaos-base' "${PROFILE}/packages.x86_64"; then
  ok "pkg ursaos-base in packages.x86_64"
else
  bad "pkg ursaos-base missing from packages.x86_64"
fi

keyring_dir="${ROOT}/packages/pkgbuilds/ursaos-keyring"
if grep -qxF 'ursaos-keyring' "${PROFILE}/packages.x86_64" \
  && [[ -f "${keyring_dir}/ursaos-repo-key.pub" ]] \
  && [[ -f "${keyring_dir}/ursaos-trusted" ]] \
  && grep -q '50585A5A4E4CD873CA5082E89B68D258BDA39AB3:4:' \
    "${keyring_dir}/ursaos-trusted" \
  && grep -q '^  ursaos-keyring$' \
    "${ROOT}/packages/pkgbuilds/ursaos-base/PKGBUILD" \
  && grep -qF 'Server = https://repo.ursaos.dev/$arch' \
    "${ROOT}/packages/pkgbuilds/ursaos-base/ursaos-base.install"; then
  ok "signed public UrsaOS repository and keyring are wired"
else
  bad "UrsaOS repository keyring or persistent Pacman configuration is incomplete"
fi

if ! grep -qxF 'ursaos-yay' "${PROFILE}/packages.x86_64" \
  && [[ ! -e "${ROOT}/packages/pkgbuilds/ursaos-yay/PKGBUILD" ]] \
  && grep -qxF 'ursaos-paru' "${PROFILE}/packages.x86_64" \
  && [[ -f "${ROOT}/packages/pkgbuilds/ursaos-paru/PKGBUILD" ]] \
  && grep -q 'usr/share/licenses/${pkgname}/LICENSE' \
    "${ROOT}/packages/pkgbuilds/ursaos-paru/PKGBUILD"; then
  ok "Yay is absent and optional source-built Paru preserves its upstream license"
else
  bad "optional Paru or Yay-removal wiring is incomplete"
fi

bearhub_dir="${ROOT}/packages/pkgbuilds/ursaos-bearhub"
if grep -qxF 'ursaos-bearhub' "${PROFILE}/packages.x86_64" \
  && [[ -f "${bearhub_dir}/PKGBUILD" ]] \
  && grep -q '^provides=("bearhub=' "${bearhub_dir}/PKGBUILD" \
  && grep -q 'usr/share/licenses/${pkgname}/LICENSE' "${bearhub_dir}/PKGBUILD" \
  && grep -q 'QT_QPA_PLATFORM=xcb' "${bearhub_dir}/PKGBUILD"; then
  ok "source-built BearHub package has pinned source, license and desktop launch integration"
else
  bad "UrsaOS BearHub package wiring is incomplete"
fi

beautysolar_dir="${ROOT}/packages/pkgbuilds/ursaos-icons-beautysolar"
if grep -qxF 'ursaos-icons-beautysolar' "${PROFILE}/packages.x86_64" \
  && [[ -f "${beautysolar_dir}/PKGBUILD" ]] \
  && grep -q '^pkgver=20260717$' "${beautysolar_dir}/PKGBUILD" \
  && grep -q "license=('GPL-3.0-only')" "${beautysolar_dir}/PKGBUILD" \
  && grep -q 'usr/share/licenses/${pkgname}/COPYING' \
    "${beautysolar_dir}/PKGBUILD"; then
  ok "optional BeautySolar theme is pinned and preserves its upstream license"
else
  bad "BeautySolar package wiring or license preservation is incomplete"
fi

desktop_dir="${ROOT}/packages/pkgbuilds/ursaos-desktop-plasma"
if grep -qxF 'ursaos-desktop-plasma' "${PROFILE}/packages.x86_64" \
  && grep -qxF 'ursaos-plasma-theme' "${PROFILE}/packages.x86_64" \
  && grep -qxF 'ursaos-kara' "${PROFILE}/packages.x86_64" \
  && grep -qxF 'ursaos-bearhub' "${PROFILE}/packages.x86_64" \
  && grep -qxF 'ursaos-bearwave' "${PROFILE}/packages.x86_64" \
  && ! grep -Eq '^(niri|dms-shell-niri|ursaos-desktop-niri|ursaos-dms-shell|ursaos-dsearch|ursaos-dankcalendar)$' \
    "${PROFILE}/packages.x86_64"; then
  ok "Legacy Plasma profile contains no retired Niri/DMS desktop packages"
else
  bad "Plasma package set is incomplete or contains retired Niri/DMS packages"
fi

if grep -q '^  plasma-meta$' "${desktop_dir}/PKGBUILD" \
  && grep -q '^  kitty$' "${desktop_dir}/PKGBUILD" \
  && grep -q '^  firefox$' "${desktop_dir}/PKGBUILD" \
  && grep -q '^  ursaos-bearhub$' "${desktop_dir}/PKGBUILD" \
  && grep -q '^  ursaos-bearwave$' "${desktop_dir}/PKGBUILD" \
  && grep -q 'QtVersion=6' "${desktop_dir}/sddm/ursaos/metadata.desktop" \
  && grep -q 'CompositorCommand=kwin_wayland' "${desktop_dir}/sddm/ursaos.conf"; then
  ok "Plasma package contains the curated desktop, Bear apps and Qt 6 SDDM setup"
else
  bad "Plasma package or SDDM integration is incomplete"
fi

if [[ -f "${ROOT}/assets/ursaos_greet_three.jpg" ]] \
  && grep -q 'ursaos_greet_three.jpg' "${desktop_dir}/PKGBUILD" \
  && grep -q 'assets/ursaos_greet_three.jpg' "${ROOT}/scripts/build-package.sh" \
  && [[ -f "${desktop_dir}/skel/.config/kitty/kitty.conf" ]] \
  && grep -q 'kitty-direct' "${ROOT}/packages/pkgbuilds/ursaos-base/fastfetch.jsonc"; then
  ok "Plasma wallpaper and Kitty/Fastfetch defaults are staged"
else
  bad "Plasma wallpaper or terminal defaults are incomplete"
fi

if grep -q '^  ursaos-bearwave$' "${ROOT}/scripts/publish-repo.sh" \
  && grep -q '^  ursaos-desktop-plasma$' "${ROOT}/scripts/publish-repo.sh" \
  && grep -q '^  ursaos-plasma-theme$' "${ROOT}/scripts/publish-repo.sh" \
  && grep -q '^  ursaos-kara$' "${ROOT}/scripts/publish-repo.sh" \
  && ! grep -q 'ursaos-desktop-niri' "${ROOT}/scripts/publish-repo.sh"; then
  ok "public repository package selection follows Plasma"
else
  bad "public repository package selection is stale"
fi

base_dir="${ROOT}/packages/pkgbuilds/ursaos-base"
if grep -q '^  fish$' "${base_dir}/PKGBUILD" \
  && grep -q '^  bat$' "${base_dir}/PKGBUILD" \
  && grep -q '^  flatpak$' "${base_dir}/PKGBUILD" \
  && grep -q '^  pkgfile$' "${base_dir}/PKGBUILD" \
  && grep -q '^  starship$' "${base_dir}/PKGBUILD" \
  && ! sed -n '/^depends=(/,/^)/p' "${base_dir}/PKGBUILD" | grep -q 'ursaos-paru' \
  && ! grep -q 'ursaos-yay' "${base_dir}/PKGBUILD" \
  && grep -q "'ursaos-paru: optional AUR helper'" "${base_dir}/PKGBUILD" \
  && [[ -f "${base_dir}/config.fish" ]] \
  && [[ -f "${base_dir}/starship.toml" ]] \
  && [[ -f "${base_dir}/fastfetch.jsonc" ]] \
  && grep -q '/usr/share/doc/pkgfile/command-not-found.fish' \
    "${base_dir}/config.fish" \
  && grep -q 'starship init fish' "${base_dir}/config.fish" \
  && grep -q "abbr --add cat 'bat --style header,snip,changes'" \
    "${base_dir}/config.fish" \
  && grep -q '^palette = "ursaos"' "${base_dir}/starship.toml" \
  && grep -q '"type": "kitty-direct"' "${base_dir}/fastfetch.jsonc" \
  && grep -q '/usr/share/ursaos/branding/ursaos-logo.png' \
    "${base_dir}/fastfetch.jsonc" \
  && grep -q 'etc/skel/.config/starship.toml' "${base_dir}/PKGBUILD" \
  && grep -q 'etc/skel/.config/fastfetch/config.jsonc' "${base_dir}/PKGBUILD" \
  && grep -q 'useradd -D -s /usr/bin/fish' \
    "${base_dir}/ursaos-base.install" \
  && grep -q 'pkgfile-update.timer' "${base_dir}/ursaos-base.install" \
  && grep -q '^_configure_pacman()' "${base_dir}/ursaos-base.install" \
  && grep -q "grep -q '^\\\\\[multilib\\\\\]\\$'" \
    "${base_dir}/ursaos-base.install" \
  && grep -q 'ConditionPathExists=!/run/archiso/bootmnt' \
    "${base_dir}/PKGBUILD" \
  && grep -q 'shell: /usr/bin/fish' \
    "${ROOT}/packages/pkgbuilds/ursaos-installer/config/modules/users.conf" \
  && grep -q -- '--shell /usr/bin/fish' \
    "${PROFILE}/airootfs/usr/local/lib/ursaos/prepare-live-user" \
  && cmp -s "${ROOT}/configs/archinstall/ursaos_profile.py" \
    "${PROFILE}/airootfs/usr/share/ursaos/archinstall/ursaos_profile.py" \
  && grep -q '"main": "UrsaOS"' "${ROOT}/configs/archinstall/config.json" \
  && grep -q '"path": "/usr/share/ursaos/archinstall/ursaos_profile.py"' \
    "${ROOT}/configs/archinstall/config.json"; then
  ok "Fish, Starship, Flatpak, Multilib and optional Paru are consistent across the base image"
else
  bad "Fish, Starship, Flatpak, Multilib or AUR-helper wiring is incomplete"
fi

if grep -qxF 'ursaos-installer' "${PROFILE}/packages.x86_64" \
  && [[ -f "${ROOT}/packages/pkgbuilds/ursaos-installer/config/settings.conf" ]] \
  && [[ -f "${ROOT}/packages/pkgbuilds/ursaos-installer/prepare-target" ]] \
  && [[ -f "${ROOT}/packages/pkgbuilds/ursaos-installer/finalize-target" ]]; then
  ok "Calamares installer package and target cleanup present"
else
  bad "Calamares installer wiring is incomplete"
fi

update_dir="${ROOT}/packages/pkgbuilds/ursaos-update"
if grep -qxF 'ursaos-update' "${PROFILE}/packages.x86_64" \
  && [[ -f "${update_dir}/PKGBUILD" ]] \
  && [[ -f "${update_dir}/ursaos-update-check.timer" ]] \
  && grep -q 'ConditionPathExists=!/run/archiso/bootmnt' \
    "${update_dir}/ursaos-update-check.service" \
  && grep -q 'pacman -Syu' "${update_dir}/ursaos-update" \
  && ! grep -Eq 'pacman -Sy([[:space:]]|$)|pacman -Su([[:space:]]|$)' \
    "${update_dir}/ursaos-update" \
  && ! find "${update_dir}" -maxdepth 1 -type f \
    \( -name '*sudoers*' -o -name 'ursaos-update.service' -o -name 'ursaos-update.timer' \) \
    -print -quit | grep -q .; then
  ok "UrsaOS updater is manual; automatic timer only checks for updates"
else
  bad "UrsaOS updater package or manual-only safety policy is incomplete"
fi

if grep -q '^  python$' \
  "${ROOT}/packages/pkgbuilds/ursaos-installer/PKGBUILD" \
  && grep -q 'validate_installer_runtime' "${ROOT}/scripts/build-iso.sh" \
  && grep -q 'Missing current package' "${ROOT}/scripts/build-iso.sh"; then
  ok "ISO build rejects stale or ABI-incomplete Calamares packages"
else
  bad "ISO build does not protect the Calamares runtime ABI"
fi

if grep -q 'EDITION="${1:-taiga}"' "${ROOT}/scripts/build-iso.sh" \
  && grep -q 'usage: $0 \[taiga|plasma\]' "${ROOT}/scripts/build-iso.sh" \
  && grep -q 'ursaos-desktop-plasma' "${ROOT}/scripts/build-package.sh" \
  && ! grep -q 'ursaos-desktop-niri' "${ROOT}/scripts/build-package.sh" \
  && ! grep -q 'ursaos-desktop-niri' "${ROOT}/scripts/build-iso.sh"; then
  ok "legacy ISO workflow excludes retired Niri packages"
else
  bad "a build workflow still exposes the retired Niri edition"
fi

calamares_dir="${ROOT}/packages/pkgbuilds/ursaos-installer"
prepare_line="$(grep -n 'shellprocess@prepare' "${calamares_dir}/config/settings.conf" | cut -d: -f1)"
initcpio_line="$(grep -nE '^      - initcpio$' "${calamares_dir}/config/settings.conf" | cut -d: -f1)"
bootloader_line="$(grep -nE '^      - bootloader$' "${calamares_dir}/config/settings.conf" | cut -d: -f1)"
finalize_line="$(grep -n 'shellprocess@finalize' "${calamares_dir}/config/settings.conf" | cut -d: -f1)"
if [[ -n "${prepare_line}" && -n "${initcpio_line}" \
  && -n "${bootloader_line}" && -n "${finalize_line}" \
  && "${prepare_line}" -lt "${initcpio_line}" \
  && "${bootloader_line}" -lt "${finalize_line}" ]]; then
  ok "Calamares cleanup order protects target initramfs and bootloader"
else
  bad "Calamares prepare/finalize module order is unsafe"
fi

if grep -q '^dontChroot: true$' \
  "${calamares_dir}/config/modules/shellprocess-prepare.conf" \
  && grep -q 'install -Dm755 /usr/lib/ursaos-installer/prepare-target.*ROOT' \
  "${calamares_dir}/config/modules/shellprocess-prepare.conf" \
  && grep -q 'chroot.*ROOT.*ursaos-prepare-target' \
  "${calamares_dir}/config/modules/shellprocess-prepare.conf"; then
  ok "Calamares prepare uses the current live-overlay script"
else
  bad "Calamares prepare can execute a stale script from the ISO squashfs"
fi

if grep -q 'source: /run/ursaos-installer/airootfs.sfs' \
  "${calamares_dir}/config/modules/unpackfs.conf" \
  && grep -q '/run/archiso/copytoram/airootfs.sfs' \
  "${calamares_dir}/ursaos-install" \
  && grep -q '/run/archiso/bootmnt/ursaos/x86_64/airootfs.sfs' \
  "${calamares_dir}/ursaos-install"; then
  ok "Calamares resolves unpackfs for USB copy-to-RAM and optical boot"
else
  bad "Calamares unpackfs source is not portable across live boot modes"
fi

mount_conf="${calamares_dir}/config/modules/mount.conf"
if [[ -f "${mount_conf}" ]] \
  && grep -q 'mountPoint: /proc' "${mount_conf}" \
  && grep -q 'mountPoint: /sys' "${mount_conf}" \
  && grep -q 'mountPoint: /dev' "${mount_conf}" \
  && grep -q 'mountPoint: /run' "${mount_conf}"; then
  ok "Calamares target chroot mounts proc, sys, dev and run"
else
  bad "Calamares target chroot virtual mounts are incomplete"
fi

bootloader_conf="${calamares_dir}/config/modules/bootloader.conf"
if grep -q '^efiBootLoader: grub$' "${bootloader_conf}" \
  && grep -q '^installHybridGRUB: false$' "${bootloader_conf}" \
  && grep -q '! -d /sys/firmware/efi' "${calamares_dir}/prepare-target" \
  && grep -q 'legacy BIOS is unsupported' "${calamares_dir}/prepare-target"; then
  ok "Calamares is guarded as a UEFI-only GRUB installation"
else
  bad "Calamares can still proceed without UEFI firmware"
fi

if grep -q 'rm -rf /etc/pacman.d/gnupg' "${calamares_dir}/prepare-target" \
  && grep -q 'pacman-key --init' "${calamares_dir}/prepare-target" \
  && grep -q 'pacman-key --populate archlinux ursaos' "${calamares_dir}/prepare-target"; then
  ok "Calamares replaces and populates the Arch and UrsaOS target keyrings"
else
  bad "Calamares target does not initialize a persistent Pacman keyring"
fi

if grep -q '^defaultFileSystemType: btrfs$' \
  "${calamares_dir}/config/modules/partition.conf" \
  && grep -q 'subvolume: /@$' "${mount_conf}" \
  && grep -q 'subvolume: /@home$' "${mount_conf}"; then
  ok "Calamares automatic install defaults to Btrfs subvolumes"
else
  bad "Calamares Btrfs default or subvolume layout is incomplete"
fi

snapshot_choice="${calamares_dir}/config/modules/packagechooser-snapshots.conf"
snapshot_setup="${calamares_dir}/config/modules/contextualprocess-snapshots.conf"
if grep -q 'packagechooser@snapshots' "${calamares_dir}/config/settings.conf" \
  && grep -q 'contextualprocess@snapshot_setup' "${calamares_dir}/config/settings.conf" \
  && grep -q '^default: snapper$' "${snapshot_choice}" \
  && grep -q '^  - id: timeshift$' "${snapshot_choice}" \
  && grep -q '^  - id: none$' "${snapshot_choice}" \
  && grep -q '^packagechooser_snapshots:$' "${snapshot_setup}" \
  && grep -q '^dontChroot: true$' "${snapshot_setup}" \
  && grep -q 'chroot.*ROOT.*ursaos-configure-snapshots' "${snapshot_setup}" \
  && grep -q 'snapper --no-dbus' "${calamares_dir}/configure-snapshots" \
  && grep -qxF 'snapper' "${PROFILE}/packages.x86_64" \
  && grep -qxF 'timeshift' "${PROFILE}/packages.x86_64" \
  && [[ -x "${calamares_dir}/configure-snapshots" ]]; then
  ok "Calamares offers exclusive Snapper, Timeshift or no snapshots"
else
  bad "Calamares snapshot selection is incomplete"
fi

kernel_choice="${calamares_dir}/config/modules/packagechooser-kernel.conf"
software_choice="${calamares_dir}/config/modules/packagechooser-software.conf"
aur_choice="${calamares_dir}/config/modules/packagechooser-aur.conf"
component_script="${calamares_dir}/configure-components"
if grep -q 'packagechooser@kernel' "${calamares_dir}/config/settings.conf" \
  && grep -q 'packagechooser@software' "${calamares_dir}/config/settings.conf" \
  && grep -q 'packagechooser@aur' "${calamares_dir}/config/settings.conf" \
  && grep -q '^default: lts$' "${kernel_choice}" \
  && grep -q '^default: bearhub$' "${software_choice}" \
  && grep -q '^default: none$' "${aur_choice}" \
  && grep -q 'kernel:standard)' "${component_script}" \
  && grep -q 'software:none)' "${component_script}" \
  && grep -q 'aur:paru)' "${component_script}" \
  && grep -q '/etc/ursaos/aur-enabled' "${component_script}" \
  && grep -q 'configure_bearhub_aur false' "${component_script}" \
  && grep -qxF 'linux-lts' "${PROFILE}/packages.x86_64" \
  && grep -qxF 'ursaos-paru' "${PROFILE}/packages.x86_64" \
  && grep -qxF 'base-devel' "${PROFILE}/packages.x86_64" \
  && grep -q 'pacman -Qq ursaos-paru base-devel' "${component_script}" \
  && grep -q 'remove_packages ursaos-paru base-devel' "${component_script}" \
  && grep -qxF 'ursaos-bearhub' "${PROFILE}/packages.x86_64"; then
  ok "Calamares offers Linux LTS, BearHub and explicit Paru/AUR choices"
else
  bad "Calamares optional component choices are incomplete"
fi

if grep -q '10-ursaos-live' "${calamares_dir}/prepare-target" \
  && grep -q '/etc/modprobe.d/broadcom-wl.conf' \
    "${calamares_dir}/prepare-target" \
  && grep -q '/usr/lib/modules.*vmlinuz' "${calamares_dir}/prepare-target" \
  && grep -q 'restore_kernel linux vmlinuz-linux' "${calamares_dir}/prepare-target" \
  && grep -q 'restore_kernel linux-lts' "${calamares_dir}/prepare-target" \
  && grep -q 'dd if=.*kernel_source.*kernel_target' "${calamares_dir}/prepare-target" \
  && grep -q 'iflag=fullblock conv=fsync' "${calamares_dir}/prepare-target" \
  && grep -q 'GRUB_TERMINAL_INPUT="console"' "${calamares_dir}/prepare-target" \
  && grep -q 'GRUB_TERMINAL_OUTPUT="gfxterm"' "${calamares_dir}/prepare-target" \
  && grep -q 'GRUB_THEME="/boot/grub/themes/ursaos/theme.txt"' "${calamares_dir}/prepare-target" \
  && grep -q 'GRUB_CMDLINE_LINUX="noresume"' "${calamares_dir}/prepare-target" \
  && ! grep -q 'quiet splash' "${calamares_dir}/prepare-target" \
  && ! grep -q 'plymouth' "${ROOT}/packages/pkgbuilds/ursaos-base/PKGBUILD" \
  && grep -q 'grub-theme' "${ROOT}/packages/pkgbuilds/ursaos-base/PKGBUILD" \
  && [[ -d "${ROOT}/packages/pkgbuilds/ursaos-base/grub-theme" ]] \
  && [[ -f "${ROOT}/packages/pkgbuilds/ursaos-base/grub-theme/theme.txt" ]] \
  && [[ -f "${ROOT}/packages/pkgbuilds/ursaos-base/grub-theme/background.png" ]] \
  && [[ -f "${ROOT}/packages/pkgbuilds/ursaos-base/grub-theme/menu_c.png" ]] \
  && [[ -f "${ROOT}/packages/pkgbuilds/ursaos-base/grub-theme/terminus-16.pf2" ]] \
  && grep -q 'configure_text_boot' "${ROOT}/packages/pkgbuilds/ursaos-base/ursaos-apply-branding" \
  && grep -q 'configure_grub_theme' "${ROOT}/packages/pkgbuilds/ursaos-base/ursaos-apply-branding" \
  && grep -q 'systemd-networkd.socket' "${calamares_dir}/finalize-target" \
  && grep -q 'plymouth' "${calamares_dir}/finalize-target" \
  && grep -q 'mkinitcpio -P' "${calamares_dir}/finalize-target" \
  && grep -q 'NetworkManager-wait-online.service' "${calamares_dir}/finalize-target" \
  && grep -q 'mkinitcpio-archiso' "${calamares_dir}/finalize-target" \
  && grep -q 'ursaos-installer' "${calamares_dir}/finalize-target" \
  && grep -q 'persist_selected_keyboard_layout' "${calamares_dir}/finalize-target" \
  && grep -q 'kxkbrc' "${calamares_dir}/finalize-target" \
  && grep -q '90-ursaos-keyboard.conf' "${calamares_dir}/finalize-target" \
  && grep -q 'LayoutList=' "${calamares_dir}/finalize-target" \
  && grep -q 'Use=true' "${calamares_dir}/finalize-target"; then
  ok "Calamares target scripts restore the kernel and remove live-only state"
else
  bad "Calamares target preparation/cleanup is incomplete"
fi

if [[ ! -e "${PROFILE}/airootfs/usr/share/applications/ursaos-install.desktop" ]] \
  && [[ ! -e "${PROFILE}/airootfs/usr/local/bin/ursaos-install" ]]; then
  ok "installer launcher is package-owned, not duplicated in airootfs"
else
  bad "legacy airootfs installer launcher still present"
fi

if [[ -L "${PROFILE}/airootfs/etc/systemd/system/display-manager.service" ]] \
  && [[ -f "${PROFILE}/airootfs/etc/sddm.conf.d/90-ursaos-live-autologin.conf" ]] \
  && [[ ! -e "${PROFILE}/airootfs/etc/systemd/system/multi-user.target.wants/greetd.service" ]] \
  && [[ ! -e "${PROFILE}/airootfs/usr/local/share/ursaos/greetd-live.toml" ]]; then
  ok "live Plasma session uses SDDM and excludes the retired greetd session"
else
  bad "composed Plasma session contains greetd or lacks SDDM autologin"
fi

if grep -q 'ursaos_lang=de' "${PROFILE}/grub/grub.cfg" \
  && grep -q 'ursaos_lang=en' "${PROFILE}/grub/grub.cfg"; then
  ok "German and English UEFI live boot entries present"
else
  bad "live boot language entries incomplete"
fi

if grep -q 'ursaos_lang=de' "${PROFILE}/airootfs/usr/local/lib/ursaos/prepare-live-user" \
  && grep -q 'de_DE.UTF-8' "${PROFILE}/airootfs/usr/local/lib/ursaos/prepare-live-user" \
  && grep -q 'en_US.UTF-8' "${PROFILE}/airootfs/usr/local/lib/ursaos/prepare-live-user" \
  && grep -q 'LANGUAGE=${live_language_fallback}' \
    "${PROFILE}/airootfs/usr/local/lib/ursaos/prepare-live-user" \
  && grep -q 'LANG=${live_locale}' \
    "${PROFILE}/airootfs/usr/local/lib/ursaos/prepare-live-user" \
  && grep -q 'XKB_DEFAULT_LAYOUT=${live_xkb_layout}' \
    "${PROFILE}/airootfs/usr/local/lib/ursaos/prepare-live-user"; then
  ok "live locale and keyboard are applied before the SDDM session"
else
  bad "live locale handoff to SDDM is incomplete"
fi

if grep -q "submenu 'Erweiterte Optionen'" "${PROFILE}/grub/grub.cfg"; then
  ok "technical UEFI boot entries grouped under advanced options"
else
  bad "advanced boot menu grouping missing"
fi

if grep -qxF 'terminal_input console' "${PROFILE}/grub/grub.cfg" \
  && grep -qxF 'terminal_output console' "${PROFILE}/grub/grub.cfg" \
  && grep -q 'loadfont /boot/grub/themes/ursaos/unicode.pf2' \
    "${PROFILE}/grub/grub.cfg" \
  && grep -q 'terminal_output gfxterm' "${PROFILE}/grub/grub.cfg" \
  && grep -q 'set theme=/boot/grub/themes/ursaos/theme.txt' \
    "${PROFILE}/grub/grub.cfg" \
  && grep -q 'stage_grub_theme' "${ROOT}/scripts/build-iso.sh" \
  && grep -q 'packages/pkgbuilds/ursaos-base/grub-theme' \
    "${ROOT}/scripts/build-iso.sh"; then
  ok "GRUB uses the UrsaOS graphical theme with console fallback"
else
  bad "GRUB graphical theme/fallback configuration is incomplete"
fi

for unit_link in \
  multi-user.target.wants/NetworkManager.service \
  multi-user.target.wants/ursaos-live-setup.service; do
  if [[ -L "${PROFILE}/airootfs/etc/systemd/system/${unit_link}" ]]; then
    ok "enabled ${unit_link##*/}"
  else
    bad "missing enablement symlink: ${unit_link}"
  fi
done

for disabled_link in \
  multi-user.target.wants/iwd.service \
  multi-user.target.wants/systemd-networkd.service \
  sockets.target.wants/systemd-networkd.socket; do
  if [[ ! -e "${PROFILE}/airootfs/etc/systemd/system/${disabled_link}" ]]; then
    ok "live conflict disabled: ${disabled_link##*/}"
  else
    bad "live network conflict still enabled: ${disabled_link}"
  fi
done

if grep -q 'ursaos_console=1' "${PROFILE}/grub/grub.cfg"; then
  ok "safe UEFI console boot path present"
else
  bad "safe console boot path missing"
fi

if grep -q 'BEGIN URSAOS_LOCAL_REPO' "${PROFILE}/pacman.conf"; then
  bad "pacman.conf contains a stale host-local UrsaOS repo"
else
  ok "pacman.conf contains no host-local build path"
fi

pkg_count="$(grep -cve '^\s*$' -e '^\s*#' "${PROFILE}/packages.x86_64" || true)"
[[ "${pkg_count}" -gt 50 ]] && ok "packages.x86_64 (${pkg_count} entries)" || bad "packages.x86_64 too small (${pkg_count})"

for p in linux linux-lts base mkinitcpio-archiso archinstall ursaos-keyring ursaos-installer ursaos-update ursaos-paru ursaos-bearhub ursaos-bearwave ursaos-icons-beautysolar ursaos-plasma-theme ursaos-kara ursaos-desktop-plasma; do
  grep -qxF "$p" "${PROFILE}/packages.x86_64" && ok "pkg $p" || bad "pkg missing: $p"
done

if [[ -d "${PROFILE}/airootfs/etc/systemd/system/multi-user.target.wants" ]]; then
  ok "systemd multi-user wants present"
else
  bad "systemd multi-user wants missing"
fi

# The active Taiga profile boots a console installer directly. Compose the
# checked-in delta separately so legacy Plasma assertions above stay intact.
taiga_profile="$(mktemp -d /tmp/ursaos-taiga-validate.XXXXXX)"
cp -a "${BASE_PROFILE}/." "${taiga_profile}/"
while IFS= read -r package; do
  [[ -z "${package}" || "${package}" == \#* ]] && continue
  sed -i "/^${package}$/d" "${taiga_profile}/packages.x86_64"
done < "${ROOT}/archiso/taiga/packages.remove"
cat "${ROOT}/archiso/taiga/packages.add" >> "${taiga_profile}/packages.x86_64"
sort -u -o "${taiga_profile}/packages.x86_64" "${taiga_profile}/packages.x86_64"
while IFS= read -r path; do
  [[ -z "${path}" || "${path}" == \#* ]] && continue
  rm -rf "${taiga_profile}/airootfs/${path}"
done < "${ROOT}/archiso/taiga/files.remove"
cp -a "${ROOT}/archiso/taiga/airootfs/." "${taiga_profile}/airootfs/"
sed -i \
  -e 's/^iso_name="ursaos"$/iso_name="ursaos-taiga"/' \
  -e "s/^bootmodes=('uefi.grub')\$/bootmodes=('uefi.systemd-boot')/" \
  "${taiga_profile}/profiledef.sh"
install -d "${taiga_profile}/efiboot/loader"
cp -a "${ROOT}/archiso/taiga/efiboot/." "${taiga_profile}/efiboot/"
for p in ursaos-desktop-hyprland ursaos-files ursaos-taiga-boot ursaos-taiga-installer ursaos-paru base-devel limine; do
  grep -qxF "${p}" "${taiga_profile}/packages.x86_64" \
    && ok "Taiga pkg ${p}" || bad "Taiga pkg missing: ${p}"
done
for p in ursaos-installer ursaos-desktop-niri dms-shell-niri grub archinstall ursaos-bearhub ursaos-bearwave; do
  if grep -qxF "${p}" "${taiga_profile}/packages.x86_64"; then
    bad "Taiga contains legacy installer/desktop package ${p}"
  fi
done
[[ -L "${taiga_profile}/airootfs/etc/systemd/system/multi-user.target.wants/ursaos-taiga-installer.service" ]] \
  && ok "Taiga installer starts on tty1" || bad "Taiga installer service not enabled"
[[ ! -e "${taiga_profile}/airootfs/etc/systemd/system/multi-user.target.wants/ursaos-live-setup.service" ]] \
  && ok "Taiga skips graphical live setup" || bad "Taiga still starts live setup"
if grep -qxF "bootmodes=('uefi.systemd-boot')" "${taiga_profile}/profiledef.sh" \
  && [[ -f "${taiga_profile}/efiboot/loader/entries/01-ursaos-taiga-de.conf" ]] \
  && [[ -f "${taiga_profile}/efiboot/loader/entries/02-ursaos-taiga-en.conf" ]] \
  && [[ -f "${taiga_profile}/efiboot/loader/entries/03-ursaos-taiga-console.conf" ]]; then
  ok "Taiga installer ISO uses UEFI systemd-boot with DE/EN/console entries"
else
  bad "Taiga installer ISO UEFI boot configuration is incomplete"
fi
rm -rf "${taiga_profile}"

echo
if [[ "${err}" -eq 0 ]]; then
  echo "Profiles look good. Build Taiga with: sudo ./scripts/build-iso.sh taiga"
  echo "  (clean work dir if a previous build failed: sudo rm -rf /var/tmp/ursaos-iso-work)"
  exit 0
else
  echo "Profile has errors."
  exit 1
fi
