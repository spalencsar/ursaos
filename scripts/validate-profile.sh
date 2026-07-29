#!/usr/bin/env bash
# Sanity-check the archiso profile without building.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PROFILE="${ROOT}/archiso/profile"
err=0
ok() { echo "  OK  $*"; }
bad() { echo "  ERR $*"; err=1; }

echo "==> Validating ${PROFILE}"

for f in profiledef.sh packages.x86_64 pacman.conf \
         syslinux/syslinux.cfg \
         syslinux/splash.png \
         grub/grub.cfg \
         grub/ursaos-background.png \
         grub/ursaos-theme.txt \
         grub/ursaos-sans-18.pf2 \
         grub/ursaos-sans-bold-18.pf2 \
         grub/ursaos-sans-bold-30.pf2 \
         grub/panel_c.png \
         grub/highlight_c.png \
         grub/highlight_e.png \
         grub/highlight_w.png \
         airootfs/etc/hostname \
         airootfs/etc/passwd \
         airootfs/etc/shadow \
         airootfs/etc/mkinitcpio.conf.d/archiso.conf \
         airootfs/etc/mkinitcpio.d/linux.preset \
         airootfs/etc/sudoers.d/10-ursaos-live \
         airootfs/etc/systemd/system/ursaos-live-setup.service \
         airootfs/etc/systemd/system/greetd.service.d/10-ursaos-live.conf \
         airootfs/usr/local/bin/ursaos-install-base \
         airootfs/usr/local/lib/ursaos/prepare-live-user \
         airootfs/usr/local/share/ursaos/greetd-live.toml \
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

[[ "${iso_name}" == "ursaos" ]] && ok "iso_name=ursaos" || bad "iso_name=${iso_name:-unset}"
[[ "${install_dir}" == "ursaos" ]] && ok "install_dir=ursaos" || bad "install_dir=${install_dir:-unset}"

if grep -q "'uefi.grub'" "${PROFILE}/profiledef.sh" \
  && ! grep -q "'uefi.systemd-boot'" "${PROFILE}/profiledef.sh"; then
  ok "UEFI uses branded GRUB menu"
else
  bad "UEFI boot mode is not exclusively uefi.grub"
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

if grep -qxF 'ursaos-yay' "${PROFILE}/packages.x86_64" \
  && grep -qxF 'ursaos-paru' "${PROFILE}/packages.x86_64" \
  && [[ -f "${ROOT}/packages/pkgbuilds/ursaos-yay/PKGBUILD" ]] \
  && [[ -f "${ROOT}/packages/pkgbuilds/ursaos-paru/PKGBUILD" ]] \
  && grep -q 'usr/share/licenses/${pkgname}/LICENSE' \
    "${ROOT}/packages/pkgbuilds/ursaos-yay/PKGBUILD" \
  && grep -q 'usr/share/licenses/${pkgname}/LICENSE' \
    "${ROOT}/packages/pkgbuilds/ursaos-paru/PKGBUILD"; then
  ok "source-built Yay and Paru packages are present with upstream licenses"
else
  bad "Yay/Paru package wiring or license installation is incomplete"
fi

bearhub_dir="${ROOT}/packages/pkgbuilds/ursaos-bearhub"
if grep -qxF 'ursaos-bearhub' "${PROFILE}/packages.x86_64" \
  && [[ -f "${bearhub_dir}/PKGBUILD" ]] \
  && grep -q '^provides=("bearhub=' "${bearhub_dir}/PKGBUILD" \
  && grep -q 'usr/share/licenses/${pkgname}/LICENSE' "${bearhub_dir}/PKGBUILD" \
  && grep -q 'QT_QPA_PLATFORM=xcb' "${bearhub_dir}/PKGBUILD"; then
  ok "source-built BearHub package has pinned source, license and Niri launch integration"
else
  bad "UrsaOS BearHub package wiring is incomplete"
fi

if grep -qxF 'ursaos-desktop-niri' "${PROFILE}/packages.x86_64"; then
  ok "pkg ursaos-desktop-niri in live image"
else
  bad "pkg ursaos-desktop-niri missing from live image"
fi

desktop_dir="${ROOT}/packages/pkgbuilds/ursaos-desktop-niri"
if grep -q '^  kitty$' "${desktop_dir}/PKGBUILD" \
  && ! grep -q '^  alacritty$' "${desktop_dir}/PKGBUILD" \
  && [[ -f "${desktop_dir}/skel/.config/kitty/kitty.conf" ]] \
  && grep -q 'TERMINAL "kitty"' \
    "${desktop_dir}/skel/.config/niri/config.kdl" \
  && grep -q 'exec kitty' "${desktop_dir}/skel/.config/niri/config.kdl" \
  && grep -q 'spawn "kitty"' \
    "${desktop_dir}/skel/.config/niri/dms/binds.kdl" \
  && grep -q '"terminalOverride": "kitty"' \
    "${desktop_dir}/skel/.local/state/DankMaterialShell/session.json" \
  && grep -q "'kitty'" "${ROOT}/configs/archinstall/ursaos_niri_profile.py" \
  && ! grep -q "'alacritty'" \
    "${ROOT}/configs/archinstall/ursaos_niri_profile.py"; then
  ok "Kitty is the consistent terminal default across Niri, DMS and archinstall"
else
  bad "Kitty terminal default is incomplete or Alacritty remains required"
fi

base_dir="${ROOT}/packages/pkgbuilds/ursaos-base"
if grep -q '^  fish$' "${base_dir}/PKGBUILD" \
  && grep -q '^  bat$' "${base_dir}/PKGBUILD" \
  && grep -q '^  flatpak$' "${base_dir}/PKGBUILD" \
  && grep -q '^  pkgfile$' "${base_dir}/PKGBUILD" \
  && grep -q '^  starship$' "${base_dir}/PKGBUILD" \
  && grep -q '^  ursaos-paru$' "${base_dir}/PKGBUILD" \
  && grep -q '^  ursaos-yay$' "${base_dir}/PKGBUILD" \
  && [[ -f "${base_dir}/config.fish" ]] \
  && [[ -f "${base_dir}/starship.toml" ]] \
  && grep -q '/usr/share/doc/pkgfile/command-not-found.fish' \
    "${base_dir}/config.fish" \
  && grep -q 'starship init fish' "${base_dir}/config.fish" \
  && grep -q "abbr --add cat 'bat --style header,snip,changes'" \
    "${base_dir}/config.fish" \
  && grep -q '^palette = "ursaos"' "${base_dir}/starship.toml" \
  && grep -q 'etc/skel/.config/starship.toml' "${base_dir}/PKGBUILD" \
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
  && cmp -s "${ROOT}/configs/archinstall/ursaos_niri_profile.py" \
    "${PROFILE}/airootfs/usr/share/ursaos/archinstall/ursaos_niri_profile.py" \
  && grep -q 'usermod --shell /usr/bin/fish' \
    "${ROOT}/configs/archinstall/ursaos_niri_profile.py"; then
  ok "Fish, Starship, Flatpak, Multilib and AUR helpers are consistent across the base image"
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

if grep -q 'source: /run/archiso/bootmnt/ursaos/x86_64/airootfs.sfs' \
  "${calamares_dir}/config/modules/unpackfs.conf"; then
  ok "Calamares unpackfs path matches install_dir=ursaos"
else
  bad "Calamares unpackfs path does not match the ISO layout"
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

if grep -q '10-ursaos-live' "${calamares_dir}/prepare-target" \
  && grep -q '/usr/lib/modules.*vmlinuz' "${calamares_dir}/prepare-target" \
  && grep -q '/boot/vmlinuz-linux' "${calamares_dir}/prepare-target" \
  && grep -q 'dd if=.*kernel_source.*kernel_target' "${calamares_dir}/prepare-target" \
  && grep -q 'iflag=fullblock conv=fsync' "${calamares_dir}/prepare-target" \
  && grep -q 'mkinitcpio-archiso' "${calamares_dir}/finalize-target" \
  && grep -q 'ursaos-installer' "${calamares_dir}/finalize-target"; then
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

if grep -q '^\[initial_session\]$' "${PROFILE}/airootfs/usr/local/share/ursaos/greetd-live.toml" \
  && grep -q '^user = "ursa"$' "${PROFILE}/airootfs/usr/local/share/ursaos/greetd-live.toml" \
  && grep -q '^command = "ursaos-niri-session"$' "${PROFILE}/airootfs/usr/local/share/ursaos/greetd-live.toml"; then
  ok "live greetd initial_session starts ursaos-niri-session as ursa"
else
  bad "live greetd session is not configured for user ursa"
fi

if grep -q "spawn-sh-at-startup .*dms\\\\.service.*kitty/d" \
  "${PROFILE}/airootfs/usr/local/lib/ursaos/prepare-live-user"; then
  ok "live setup suppresses the timed Kitty fallback"
else
  bad "live setup does not suppress the timed Kitty fallback"
fi

if grep -q 'ursaos_lang=de' "${PROFILE}/grub/grub.cfg" \
  && grep -q 'ursaos_lang=en' "${PROFILE}/grub/grub.cfg" \
  && grep -q 'ursaos_lang=de' "${PROFILE}/syslinux/archiso_sys-linux.cfg" \
  && grep -q 'ursaos_lang=en' "${PROFILE}/syslinux/archiso_sys-linux.cfg"; then
  ok "German and English live boot entries present"
else
  bad "live boot language entries incomplete"
fi

if grep -q 'ursaos_lang=de' "${PROFILE}/airootfs/usr/local/lib/ursaos/prepare-live-user" \
  && grep -q 'de_DE.UTF-8' "${PROFILE}/airootfs/usr/local/lib/ursaos/prepare-live-user" \
  && grep -q 'en_US.UTF-8' "${PROFILE}/airootfs/usr/local/lib/ursaos/prepare-live-user" \
  && grep -q 'EnvironmentFile=-/run/ursaos-live-locale' \
    "${PROFILE}/airootfs/etc/systemd/system/greetd.service.d/10-ursaos-live.conf"; then
  ok "live language is applied before greetd"
else
  bad "live locale handoff to greetd is incomplete"
fi

if grep -q "submenu 'Erweiterte Optionen'" "${PROFILE}/grub/grub.cfg" \
  && grep -q '^MENU BEGIN advanced$' "${PROFILE}/syslinux/archiso_sys-linux.cfg"; then
  ok "technical boot entries grouped under advanced options"
else
  bad "advanced boot menu grouping missing"
fi

if grep -q 'set ursaos_grub_dir="(${ARCHISO_HINT})/boot/grub"' "${PROFILE}/grub/grub.cfg" \
  && grep -q 'loadfont "${prefix}/fonts/unicode.pf2"' "${PROFILE}/grub/grub.cfg" \
  && grep -q 'loadfont .*ursaos-sans-18.pf2' "${PROFILE}/grub/grub.cfg" \
  && grep -q 'set gfxmode="1920x1080,1600x900,1366x768,1280x720,1024x768,auto"' "${PROFILE}/grub/grub.cfg" \
  && grep -q 'set theme=.*ursaos-theme.txt' "${PROFILE}/grub/grub.cfg" \
  && grep -q 'selected_item_pixmap_style = "highlight_\*.png"' "${PROFILE}/grub/ursaos-theme.txt" \
  && grep -q 'menu_pixmap_style = "panel_\*.png"' "${PROFILE}/grub/ursaos-theme.txt" \
  && grep -q 'icon_width = 0' "${PROFILE}/grub/ursaos-theme.txt" \
  && grep -q 'desktop-image: "ursaos-background.png"' "${PROFILE}/grub/ursaos-theme.txt"; then
  ok "GRUB loads the flat UrsaOS text menu theme"
else
  bad "GRUB theme wiring is incomplete"
fi

for unit_link in \
  multi-user.target.wants/NetworkManager.service \
  multi-user.target.wants/greetd.service \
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

if grep -q 'ursaos_console=1' "${PROFILE}/grub/grub.cfg" \
  && grep -q 'ursaos_console=1' "${PROFILE}/syslinux/archiso_sys-linux.cfg"; then
  ok "safe console boot path present"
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

for p in linux base mkinitcpio-archiso syslinux archinstall ursaos-keyring ursaos-installer ursaos-update ursaos-yay ursaos-paru ursaos-bearhub; do
  grep -qxF "$p" "${PROFILE}/packages.x86_64" && ok "pkg $p" || bad "pkg missing: $p"
done

if [[ -d "${PROFILE}/airootfs/etc/systemd/system/multi-user.target.wants" ]]; then
  ok "systemd multi-user wants present"
else
  bad "systemd multi-user wants missing"
fi

echo
if [[ "${err}" -eq 0 ]]; then
  echo "Profile looks good. Build with:  sudo ./scripts/build-iso.sh"
  echo "  (clean work dir if a previous build failed: sudo rm -rf /var/tmp/ursaos-iso-work)"
  exit 0
else
  echo "Profile has errors."
  exit 1
fi
