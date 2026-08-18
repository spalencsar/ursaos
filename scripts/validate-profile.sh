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
         grub/grub.cfg \
         grub/loopback.cfg \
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
  ok "source-built BearHub package has pinned source, license and Niri launch integration"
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

dms_shell_dir="${ROOT}/packages/pkgbuilds/ursaos-dms-shell"
dsearch_dir="${ROOT}/packages/pkgbuilds/ursaos-dsearch"
dankcalendar_dir="${ROOT}/packages/pkgbuilds/ursaos-dankcalendar"
desktop_dir="${ROOT}/packages/pkgbuilds/ursaos-desktop-niri"
if grep -qxF 'ursaos-dms-shell' "${PROFILE}/packages.x86_64" \
  && grep -qxF 'ursaos-dsearch' "${PROFILE}/packages.x86_64" \
  && grep -qxF 'ursaos-dankcalendar' "${PROFILE}/packages.x86_64" \
  && grep -q 'Register("ursaos"' \
    "${dms_shell_dir}/0001-support-ursaos-as-arch-family.patch" \
  && grep -q 'DMS_GREET_SESSION_ALLOWLIST' \
    "${dms_shell_dir}/0002-greeter-session-allowlist.patch" \
  && grep -q '0002-greeter-session-allowlist.patch' \
    "${dms_shell_dir}/PKGBUILD" \
  && grep -q 'usr/share/licenses/${pkgname}/LICENSE' \
    "${dms_shell_dir}/PKGBUILD" \
  && grep -q 'Modules/Greetd/assets/dms-greeter' \
    "${dms_shell_dir}/PKGBUILD" \
  && grep -q 'sysusers-dms-greeter.conf' \
    "${dms_shell_dir}/PKGBUILD" \
  && grep -q 'tmpfiles-dms-greeter.conf' \
    "${dms_shell_dir}/PKGBUILD" \
  && grep -q 'systemd-sysusers' \
    "${dms_shell_dir}/ursaos-dms-shell.install" \
  && grep -q 's#/usr/local/bin/dsearch#/usr/bin/dsearch#' \
    "${dsearch_dir}/PKGBUILD" \
  && grep -q 'default.target.wants/dsearch.service' \
    "${dsearch_dir}/PKGBUILD" \
  && grep -q 'usr/share/licenses/${pkgname}/LICENSE' \
    "${dsearch_dir}/PKGBUILD" \
  && grep -q 'usr/share/licenses/${pkgname}/LICENSE' \
    "${dankcalendar_dir}/PKGBUILD"; then
  ok "DMS UrsaOS support and optional search/calendar integrations are packaged"
else
  bad "DMS UrsaOS support or optional integration packaging is incomplete"
fi

if grep -q '^  pavucontrol$' "${desktop_dir}/PKGBUILD" \
  && grep -q '^  blueman$' "${desktop_dir}/PKGBUILD" \
  && grep -q '0004-advanced-audio-bluetooth-tools.patch' \
    "${dms_shell_dir}/PKGBUILD" \
  && grep -q 'Quickshell.execDetached(\["pavucontrol"\])' \
    "${dms_shell_dir}/0004-advanced-audio-bluetooth-tools.patch" \
  && grep -q 'Quickshell.execDetached(\["blueman-manager"\])' \
    "${dms_shell_dir}/0004-advanced-audio-bluetooth-tools.patch" \
  && [[ -f "${dms_shell_dir}/translations/de-system-tools.json" ]]; then
  ok "advanced audio and Bluetooth tools are packaged and linked from DMS"
else
  bad "advanced audio or Bluetooth integration is incomplete"
fi

if grep -q 'dms-greeter --command niri -p /usr/share/quickshell/dms' \
    "${desktop_dir}/ursaos-greeter" \
  && grep -q 'DMS_GREET_SESSION_ALLOWLIST=ursaos-niri.desktop' \
    "${desktop_dir}/ursaos-greeter" \
  && ! grep -q -- '--sessions' "${desktop_dir}/ursaos-greeter" \
  && ! grep -q -- '--remember-user-session' "${desktop_dir}/ursaos-greeter" \
  && grep -q 'command -v tuigreet' "${desktop_dir}/ursaos-greeter" \
  && grep -q 'exec agreety' "${desktop_dir}/ursaos-greeter" \
  && grep -q '^  acl$' "${desktop_dir}/PKGBUILD" \
  && grep -q 'dms-greeter/session.json' \
    "${desktop_dir}/ursaos-desktop-niri.install"; then
  ok "DankGreeter is restricted to UrsaOS Niri with text recovery"
else
  bad "DankGreeter session restriction or text recovery is incomplete"
fi

if [[ -f "${ROOT}/assets/ursaos_greet_one.jpg" ]] \
  && [[ -f "${ROOT}/assets/ursaos_greet_two.jpg" ]] \
  && [[ -f "${ROOT}/assets/ursaos_greet_three.jpg" ]] \
  && grep -q 'ursaos_greet_one.jpg' "${desktop_dir}/PKGBUILD" \
  && grep -q 'ursaos_greet_two.jpg' "${desktop_dir}/PKGBUILD" \
  && grep -q 'ursaos_greet_three.jpg' "${desktop_dir}/PKGBUILD" \
  && grep -q 'ursaos-greet-one.jpg' \
    "${desktop_dir}/skel/.local/state/DankMaterialShell/session.json" \
  && grep -q 'assets/ursaos_greet_one.jpg' \
    "${ROOT}/scripts/build-package.sh"; then
  ok "UrsaOS wallpaper set is staged and the first variant is the new default"
else
  bad "UrsaOS wallpaper packaging or default selection is incomplete"
fi

if grep -qxF 'ursaos-desktop-niri' "${PROFILE}/packages.x86_64"; then
  ok "pkg ursaos-desktop-niri in live image"
else
  bad "pkg ursaos-desktop-niri missing from live image"
fi

if grep -q '^  ursaos-bearwave$' "${ROOT}/scripts/publish-repo.sh" \
  && grep -q '^  ursaos-base$' \
    "${ROOT}/packages/pkgbuilds/ursaos-installer/PKGBUILD" \
  && ! sed -n '/^depends=(/,/^)/p' \
    "${ROOT}/packages/pkgbuilds/ursaos-installer/PKGBUILD" \
    | grep -q 'ursaos-desktop-niri' \
  && grep -q 'if \[\[ -x /usr/bin/ursaos-apply-dms-branding \]\]' \
    "${ROOT}/packages/pkgbuilds/ursaos-installer/finalize-target"; then
  ok "public repository and Calamares follow the active Niri+DMS product line"
else
  bad "public repository or Calamares wiring does not match the active Niri+DMS product line"
fi

if grep -qxF 'dms-shell-niri' "${PROFILE}/packages.x86_64" \
  && grep -q '^  dms-shell-niri$' "${desktop_dir}/PKGBUILD"; then
  ok "Niri is the explicit DMS compositor provider"
else
  bad "DMS compositor provider is not pinned to Niri"
fi

if grep -q '^  python-typing_extensions$' "${desktop_dir}/PKGBUILD" \
  && grep -q '^  kitty$' "${desktop_dir}/PKGBUILD" \
  && grep -q '^  papirus-icon-theme$' "${desktop_dir}/PKGBUILD" \
  && grep -q "icon-theme='Papirus-Dark'" \
    "${desktop_dir}/90_ursaos-icons.gschema.override" \
  && grep -q '^gtk-icon-theme-name=Papirus-Dark$' \
    "${desktop_dir}/gtk-settings.ini" \
  && grep -q 'QT_QPA_PLATFORMTHEME "gtk3"' \
    "${desktop_dir}/skel/.config/niri/config.kdl" \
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
  ok "Kitty and Papirus-Dark are consistent desktop defaults"
else
  bad "Kitty, Papirus-Dark or desktop integration is incomplete"
fi

if [[ -f "${desktop_dir}/90-ursaos-keyboard-backlight.rules" ]] \
  && grep -q 'KERNEL=="\*kbd_backlight\*"' \
    "${desktop_dir}/90-ursaos-keyboard-backlight.rules" \
  && grep -q 'XF86KbdBrightnessUp' \
    "${desktop_dir}/skel/.config/niri/dms/binds.kdl" \
  && grep -q 'XF86KbdBrightnessDown' \
    "${desktop_dir}/skel/.config/niri/dms/binds.kdl" \
  && grep -q '90-ursaos-keyboard-backlight.rules' \
    "${desktop_dir}/PKGBUILD"; then
  ok "keyboard-backlight permissions and Niri bindings are packaged"
else
  bad "keyboard-backlight permissions or Niri bindings are incomplete"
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
  && grep -q '^    fastfetch$' "${base_dir}/config.fish" \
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
  && cmp -s "${ROOT}/configs/archinstall/ursaos_niri_profile.py" \
    "${PROFILE}/airootfs/usr/share/ursaos/archinstall/ursaos_niri_profile.py" \
  && grep -q 'usermod --shell /usr/bin/fish' \
    "${ROOT}/configs/archinstall/ursaos_niri_profile.py"; then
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
  && grep -q 'ursaos_lang=en' "${PROFILE}/grub/grub.cfg"; then
  ok "German and English UEFI live boot entries present"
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

for p in linux linux-lts base mkinitcpio-archiso archinstall ursaos-keyring ursaos-installer ursaos-update ursaos-paru ursaos-bearhub ursaos-icons-beautysolar ursaos-dms-shell ursaos-dsearch ursaos-dankcalendar; do
  grep -qxF "$p" "${PROFILE}/packages.x86_64" && ok "pkg $p" || bad "pkg missing: $p"
done

if [[ -d "${PROFILE}/airootfs/etc/systemd/system/multi-user.target.wants" ]]; then
  ok "systemd multi-user wants present"
else
  bad "systemd multi-user wants missing"
fi

echo
if [[ "${err}" -eq 0 ]]; then
  echo "Profiles look good. Build with: sudo ./scripts/build-iso.sh"
  echo "  (clean work dir if a previous build failed: sudo rm -rf /var/tmp/ursaos-iso-work)"
  exit 0
else
  echo "Profile has errors."
  exit 1
fi
