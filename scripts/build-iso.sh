#!/usr/bin/env bash
# Build the UrsaOS Taiga installer ISO with archiso (UEFI systemd-boot -> tty1 gum TUI).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE_PROFILE="${ROOT}/archiso/profile"
TAIGA_PROFILE="${ROOT}/archiso/taiga"
OUT_DIR="${ROOT}/out"
HOST_REPO="${ROOT}/packages/repo"
LIVE_REPO_REL="srv/ursaos/repo"

TAIGA_PACKAGES=(
  ursaos-keyring
  ursaos-base
  ursaos-update
  ursaos-paru
  ursaos-taiga-boot
  ursaos-taiga-installer
  ursaos-desktop-hyprland
  ursaos-files
  ursaos-view
  ursaos-edit
  ursaos-archive
  ursaos-pdf
  ursaos-media
  ursaos-deskify
  ursaos-webapps
  ursaos-netmount
  ursaos-keepwell
  ursaos-backup
  ursaos-greeter
  hyprland-plugin-hyprbars
)

die() { echo "error: $*" >&2; exit 1; }

if ! command -v mkarchiso >/dev/null 2>&1; then
  die "mkarchiso not found. Install:  sudo pacman -S archiso"
fi
if [[ "${EUID}" -ne 0 ]]; then
  die "building an ISO requires root. Re-run:  sudo $0"
fi
[[ $# -eq 0 || "${1:-}" == "taiga" ]] || die "usage: $0 [taiga]"

# Compose into a local temporary copy so failed builds never mutate source files.
PROFILE="$(mktemp -d /var/tmp/ursaos-profile.XXXXXX)"
cp -a "${BASE_PROFILE}/." "${PROFILE}/"

LIVE_REPO="${PROFILE}/airootfs/${LIVE_REPO_REL}"
PACMAN_CONF="${PROFILE}/pacman.conf"
WORK_DIR="${URSAOS_WORK_DIR:-/var/tmp/ursaos-iso-work}"

cleanup_build_state() {
  rm -rf "${LIVE_REPO}"
  if grep -q 'BEGIN URSAOS_LOCAL_REPO' "${PACMAN_CONF}" 2>/dev/null; then
    sed -i '/# BEGIN URSAOS_LOCAL_REPO/,/# END URSAOS_LOCAL_REPO/d' "${PACMAN_CONF}"
    while [[ -s "${PACMAN_CONF}" && -z "$(tail -n 1 "${PACMAN_CONF}")" ]]; do
      sed -i '$d' "${PACMAN_CONF}"
    done
  fi
  rm -rf "${PROFILE}"
}
trap cleanup_build_state EXIT

apply_taiga_delta() {
  [[ -d "${TAIGA_PROFILE}" ]] || die "missing Taiga profile: ${TAIGA_PROFILE}"
  local path
  while IFS= read -r path; do
    [[ -z "${path}" || "${path}" == \#* ]] && continue
    sed -i "/^${path}$/d" "${PROFILE}/packages.x86_64"
  done < "${TAIGA_PROFILE}/packages.remove"
  while IFS= read -r path; do
    [[ -z "${path}" || "${path}" == \#* ]] && continue
    printf '%s\n' "${path}" >> "${PROFILE}/packages.x86_64"
  done < "${TAIGA_PROFILE}/packages.add"
  sort -u -o "${PROFILE}/packages.x86_64" "${PROFILE}/packages.x86_64"
  while IFS= read -r path; do
    [[ -z "${path}" || "${path}" == \#* ]] && continue
    rm -rf "${PROFILE}/airootfs/${path}"
  done < "${TAIGA_PROFILE}/files.remove"
  cp -a "${TAIGA_PROFILE}/airootfs/." "${PROFILE}/airootfs/"
  sed -i \
    -e 's/^iso_name="ursaos"$/iso_name="ursaos-taiga"/' \
    -e 's/^iso_application="UrsaOS Try & Install Live ISO"$/iso_application="UrsaOS Taiga Installer ISO"/' \
    -e "s/^bootmodes=('uefi.grub')\$/bootmodes=('uefi.systemd-boot')/" \
    "${PROFILE}/profiledef.sh"
  install -d "${PROFILE}/efiboot/loader"
  cp -a "${TAIGA_PROFILE}/efiboot/." "${PROFILE}/efiboot/"
}

if [[ -x "${ROOT}/scripts/sync-branding.sh" ]]; then
  bash "${ROOT}/scripts/sync-branding.sh" || true
fi

ensure_ursaos_packages() {
  shopt -s nullglob
  mkdir -p "${HOST_REPO}"

  local need=0 p
  for p in "${TAIGA_PACKAGES[@]}"; do
    local pkgbuild="${ROOT}/packages/pkgbuilds/${p}/PKGBUILD"
    if [[ ! -f "${pkgbuild}" ]]; then
      local prebuilt=( "${HOST_REPO}/${p}-"*.pkg.tar.zst "${HOST_REPO}/${p}-"*.pkg.tar.xz )
      [[ ${#prebuilt[@]} -gt 0 ]] || die "missing prebuilt package ${p} in ${HOST_REPO}"
      continue
    fi
    local pkgver pkgrel
    pkgver="$(sed -n 's/^pkgver=//p' "${pkgbuild}" | head -n 1)"
    pkgrel="$(sed -n 's/^pkgrel=//p' "${pkgbuild}" | head -n 1)"
    [[ -n "${pkgver}" && -n "${pkgrel}" ]] || die "cannot determine pkgver/pkgrel for ${p}"
    local hits=( "${HOST_REPO}/${p}-${pkgver}-${pkgrel}-"*.pkg.tar.zst
                 "${HOST_REPO}/${p}-${pkgver}-${pkgrel}-"*.pkg.tar.xz )
    if [[ ${#hits[@]} -eq 0 ]]; then
      echo "==> Missing current package: ${p} ${pkgver}-${pkgrel}"
      need=1
      break
    fi
  done

  if [[ "${need}" -eq 1 || "${URSAOS_REBUILD_PKG:-0}" == "1" ]]; then
    if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
      sudo -u "${SUDO_USER}" -H bash "${ROOT}/scripts/build-package.sh" all
    else
      die "missing packages. Run:  ./scripts/build-package.sh all"
    fi
  fi

  (
    cd "${HOST_REPO}"
    shopt -s nullglob
    local pkgs=() matches latest
    for p in "${TAIGA_PACKAGES[@]}"; do
      matches=( "${p}"-*.pkg.tar.zst "${p}"-*.pkg.tar.xz )
      [[ ${#matches[@]} -gt 0 ]] || continue
      latest="$(printf '%s\n' "${matches[@]}" | sort -V | tail -n 1)"
      pkgs+=("${latest}")
    done
    [[ ${#pkgs[@]} -gt 0 ]] || die "no ursaos-*.pkg.tar.* in ${HOST_REPO}"
    mapfile -t pkgs < <(printf '%s\n' "${pkgs[@]}" | sort -V)
    rm -f ursaos.db* ursaos.files*
    repo-add -q ursaos.db.tar.zst "${pkgs[@]}"
  )

  for p in "${TAIGA_PACKAGES[@]}"; do
    local hits=( "${HOST_REPO}/${p}"-*.pkg.tar.* )
    [[ ${#hits[@]} -gt 0 ]] || die "missing ${p} in ${HOST_REPO}"
    echo "    $(printf '%s\n' "${hits[@]}" | sort -V | tail -n 1 | xargs -r basename)"
  done
}

inject_build_repo() {
  local abs_repo
  abs_repo="$(cd "${HOST_REPO}" && pwd)"
  cat >> "${PACMAN_CONF}" << EOF

# BEGIN URSAOS_LOCAL_REPO
[ursaos]
SigLevel = Optional TrustAll
Server = file://${abs_repo}
# END URSAOS_LOCAL_REPO
EOF
  echo "==> pacman.conf [ursaos] -> file://${abs_repo}"
}

stage_live_repo() {
  echo "==> Staging latest Taiga packages at /${LIVE_REPO_REL}"
  rm -rf "${LIVE_REPO}"
  mkdir -p "${LIVE_REPO}"
  shopt -s nullglob
  local p latest
  for p in "${TAIGA_PACKAGES[@]}"; do
    local matches=( "${HOST_REPO}/${p}"-*.pkg.tar.zst "${HOST_REPO}/${p}"-*.pkg.tar.xz )
    [[ ${#matches[@]} -gt 0 ]] || die "missing ${p} while staging live repo"
    latest="$(printf '%s\n' "${matches[@]}" | sort -V | tail -n 1)"
    cp -a "${latest}" "${LIVE_REPO}/"
  done
  (
    cd "${LIVE_REPO}"
    local live_packages=( ./*.pkg.tar.zst ./*.pkg.tar.xz )
    repo-add -q ursaos.db.tar.zst "${live_packages[@]}"
  )
}

apply_taiga_delta
ensure_ursaos_packages
inject_build_repo
stage_live_repo

for p in "${TAIGA_PACKAGES[@]}"; do
  grep -qxF "${p}" "${PROFILE}/packages.x86_64" || echo "${p}" >> "${PROFILE}/packages.x86_64"
done
sort -u -o "${PROFILE}/packages.x86_64" "${PROFILE}/packages.x86_64"

mkdir -p "${WORK_DIR}" "${OUT_DIR}"
FSTYPE="$(findmnt -n -o FSTYPE --target "${WORK_DIR}" 2>/dev/null || true)"
case "${FSTYPE}" in
  nfs|nfs4|cifs|smb3|fuse.sshfs)
    echo "warning: work dir is on ${FSTYPE} (${WORK_DIR}). Prefer local disk." >&2
    ;;
esac

echo "==> UrsaOS Taiga ISO build"
echo "    profile: ${PROFILE}"
echo "    work:    ${WORK_DIR} (fstype=${FSTYPE:-unknown})"
echo "    out:     ${OUT_DIR}"
echo "    date:    $(date -Iseconds)"
echo

if [[ "${URSAOS_KEEP_WORK:-0}" != "1" ]]; then
  echo "==> Cleaning work directory"
  rm -rf "${WORK_DIR:?}/"*
fi

LOG="${OUT_DIR}/build-$(date +%Y%m%d-%H%M%S).log"
echo "==> Running mkarchiso (log: ${LOG})"
mkarchiso -v -w "${WORK_DIR}" -o "${OUT_DIR}" "${PROFILE}" 2>&1 | tee "${LOG}"

latest_iso="$(find "${OUT_DIR}" -maxdepth 1 -type f -name 'ursaos-taiga-*.iso' \
  -printf '%T@ %p\n' | sort -n | tail -n 1 | cut -d' ' -f2-)"
[[ -n "${latest_iso}" ]] || die "mkarchiso completed but no Taiga ISO was found in ${OUT_DIR}"
(
  cd "${OUT_DIR}"
  sha256sum "${latest_iso##*/}" > "${latest_iso##*/}.sha256"
)
echo "==> SHA-256: ${latest_iso}.sha256"
cat "${latest_iso}.sha256"
echo
echo "==> Done: ${latest_iso}"
