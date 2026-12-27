#!/usr/bin/env bash
# Build UrsaOS media with archiso. Taiga starts its direct installer on tty1;
# the legacy Plasma image keeps its Calamares live-copy path.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BASE_PROFILE="${ROOT}/archiso/profile"
PLASMA_PROFILE="${ROOT}/archiso/plasma"
TAIGA_PROFILE="${ROOT}/archiso/taiga"
PROFILE=""
OUT_DIR="${ROOT}/out"
HOST_REPO="${ROOT}/packages/repo"
LIVE_REPO_REL="srv/ursaos/repo"

die() { echo "error: $*" >&2; exit 1; }

if ! command -v mkarchiso >/dev/null 2>&1; then
  die "mkarchiso not found. Install:  sudo pacman -S archiso"
fi

if [[ "${EUID}" -ne 0 ]]; then
  die "building an ISO requires root. Re-run:  sudo $0"
fi

EDITION="${1:-taiga}"
[[ $# -le 1 ]] || die "usage: $0 [taiga|plasma]"
[[ "${EDITION}" == taiga || "${EDITION}" == plasma ]] || die "usage: $0 [taiga|plasma]"
if [[ "${EDITION}" == taiga ]]; then
  EDITION_PACKAGES=(ursaos-keyring ursaos-base ursaos-update ursaos-paru
    ursaos-taiga-boot ursaos-taiga-installer ursaos-desktop-hyprland ursaos-files)
else
  EDITION_PACKAGES=(ursaos-keyring ursaos-paru ursaos-bearhub ursaos-bearwave
    ursaos-icons-beautysolar ursaos-plasma-theme ursaos-kara
    ursaos-base ursaos-update ursaos-installer ursaos-desktop-plasma)
fi

# Never mutate the checked-in profiles. Compose Plasma in a local temporary
# copy so a failed build cannot leave the source profile partly applied.
PROFILE="$(mktemp -d /var/tmp/ursaos-profile.XXXXXX)"
cp -a "${BASE_PROFILE}/." "${PROFILE}/"

LIVE_REPO="${PROFILE}/airootfs/${LIVE_REPO_REL}"
PACMAN_CONF="${PROFILE}/pacman.conf"
GRUB_THEME_DIR="${PROFILE}/grub/themes/ursaos"

apply_plasma_delta() {
  [[ -d "${PLASMA_PROFILE}" ]] || die "missing Plasma profile: ${PLASMA_PROFILE}"
  echo "==> Applying checked-in Plasma profile: ${PLASMA_PROFILE}"

  local path
  while IFS= read -r path; do
    [[ -z "${path}" || "${path}" == \#* ]] && continue
    sed -i "/^${path}$/d" "${PROFILE}/packages.x86_64"
  done < "${PLASMA_PROFILE}/packages.remove"
  while IFS= read -r path; do
    [[ -z "${path}" || "${path}" == \#* ]] && continue
    printf '%s\n' "${path}" >> "${PROFILE}/packages.x86_64"
  done < "${PLASMA_PROFILE}/packages.add"
  sort -u -o "${PROFILE}/packages.x86_64" "${PROFILE}/packages.x86_64"

  while IFS= read -r path; do
    [[ -z "${path}" || "${path}" == \#* ]] && continue
    rm -rf "${PROFILE}/airootfs/${path}"
  done < "${PLASMA_PROFILE}/files.remove"
  cp -a "${PLASMA_PROFILE}/airootfs/." "${PROFILE}/airootfs/"
  ln -sfn /usr/lib/systemd/system/sddm.service \
    "${PROFILE}/airootfs/etc/systemd/system/display-manager.service"

  # Edition metadata is maintained in archiso/plasma/profiledef.sh.
  # shellcheck disable=SC1091
  source "${PLASMA_PROFILE}/profiledef.sh"
  apply_ursaos_plasma_profile
  sed -i \
    -e 's/^iso_name="ursaos"$/iso_name="ursaos-plasma"/' \
    -e 's/^iso_application="UrsaOS Try & Install Live ISO"$/iso_application="UrsaOS Plasma Try & Install Live ISO"/' \
    "${PROFILE}/profiledef.sh"
}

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

if [[ -n "${URSAOS_WORK_DIR:-}" ]]; then
  WORK_DIR="${URSAOS_WORK_DIR}"
else
  WORK_DIR="/var/tmp/ursaos-iso-work"
fi

[[ -f "${PROFILE}/profiledef.sh" ]] || die "missing profile at ${PROFILE}"
[[ -f "${PROFILE}/packages.x86_64" ]] || die "missing packages.x86_64"

cleanup_build_state() {
  if [[ -d "${LIVE_REPO}" ]]; then
    rm -rf "${LIVE_REPO}"
  fi
  if grep -q 'BEGIN URSAOS_LOCAL_REPO' "${PACMAN_CONF}"; then
    sed -i '/# BEGIN URSAOS_LOCAL_REPO/,/# END URSAOS_LOCAL_REPO/d' "${PACMAN_CONF}"
    while [[ -s "${PACMAN_CONF}" && -z "$(tail -n 1 "${PACMAN_CONF}")" ]]; do
      sed -i '$d' "${PACMAN_CONF}"
    done
  fi
  rm -rf "${GRUB_THEME_DIR}"
  [[ -n "${PROFILE}" && "${PROFILE}" != "${BASE_PROFILE}" ]] && rm -rf "${PROFILE}"
}
trap cleanup_build_state EXIT

if [[ -x "${ROOT}/scripts/sync-branding.sh" ]]; then
  bash "${ROOT}/scripts/sync-branding.sh" || true
fi

# Keep only custom UrsaOS metapackages in packages/repo (drop bulk offline Arch pkgs)
prune_host_repo() {
  shopt -s nullglob
  mkdir -p "${HOST_REPO}"
  local f
  for f in "${HOST_REPO}"/*; do
    [[ -e "${f}" ]] || continue
    local base
    base="$(basename "${f}")"
    case "${base}" in
      ursaos-*-debug-*.pkg.tar.*) rm -f "${f}" ;;
      ursaos-*.pkg.tar.zst|ursaos-*.pkg.tar.xz|ursaos-*.pkg.tar.zst.sig|.gitkeep) ;;
      ursaos.db|ursaos.db.tar.zst|ursaos.files|ursaos.files.tar.zst) ;;
      *)
        # Remove offline bulk (linux-*, niri-*, core.db, extra.db, …)
        rm -f "${f}"
        ;;
    esac
  done
  # Drop core/extra aliases from old offline mode
  rm -f "${HOST_REPO}"/core.db* "${HOST_REPO}"/core.files* \
        "${HOST_REPO}"/extra.db* "${HOST_REPO}"/extra.files*
}

ensure_ursaos_packages() {
  shopt -s nullglob
  prune_host_repo

  local need=0
  local p
  local packages=("${EDITION_PACKAGES[@]}")

  for p in "${packages[@]}"; do
    local pkgbuild="${ROOT}/packages/pkgbuilds/${p}/PKGBUILD"
    local pkgver pkgrel
    pkgver="$(sed -n 's/^pkgver=//p' "${pkgbuild}" | head -n 1)"
    pkgrel="$(sed -n 's/^pkgrel=//p' "${pkgbuild}" | head -n 1)"
    [[ -n "${pkgver}" && -n "${pkgrel}" ]] \
      || die "cannot determine pkgver/pkgrel for ${p}"

    local hits=( "${HOST_REPO}/${p}-${pkgver}-${pkgrel}-"*.pkg.tar.zst \
                 "${HOST_REPO}/${p}-${pkgver}-${pkgrel}-"*.pkg.tar.xz )
    if [[ ${#hits[@]} -eq 0 ]]; then
      echo "==> Missing current package: ${p} ${pkgver}-${pkgrel}"
      need=1
      break
    fi
  done
  if [[ "${EDITION}" == plasma ]]; then
    compgen -G "${HOST_REPO}/ursaos-desktop-plasma-*.pkg.tar.*" >/dev/null || need=1
    compgen -G "${HOST_REPO}/ursaos-plasma-theme-*.pkg.tar.*" >/dev/null || need=1
  fi

  if [[ "${need}" -eq 1 || "${URSAOS_REBUILD_PKG:-0}" == "1" ]]; then
    echo "==> Building UrsaOS metapackages"
    if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
      sudo -u "${SUDO_USER}" -H bash "${ROOT}/scripts/build-package.sh" all
    else
      die "missing metapackages. Run:  ./scripts/build-package.sh all"
    fi
    plasma_pkg_missing=0
    if \
      ! compgen -G "${HOST_REPO}/ursaos-desktop-plasma-*.pkg.tar.*" >/dev/null; then
      plasma_pkg_missing=1
    fi
    if \
      ! compgen -G "${HOST_REPO}/ursaos-plasma-theme-*.pkg.tar.*" >/dev/null; then
      plasma_pkg_missing=1
    fi
    if [[ "${EDITION}" == plasma ]] && \
      [[ "${URSAOS_REBUILD_PKG:-0}" == "1" || "${plasma_pkg_missing}" == "1" ]]; then
      if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
        sudo -u "${SUDO_USER}" -H bash "${ROOT}/scripts/build-package.sh" ursaos-plasma-theme
        sudo -u "${SUDO_USER}" -H bash "${ROOT}/scripts/build-package.sh" ursaos-desktop-plasma
      else
        die "missing Plasma packages. Run: ./scripts/build-package.sh ursaos-plasma-theme ursaos-desktop-plasma"
      fi
    fi
    prune_host_repo
  fi

  # Refresh db with only ursaos packages
  (
    cd "${HOST_REPO}"
    shopt -s nullglob
    local pkgs=()
    local package matches latest
    local all_repo_packages=(
      ursaos-keyring ursaos-paru ursaos-bearhub ursaos-bearwave
      ursaos-icons-beautysolar
      ursaos-base ursaos-update ursaos-installer
      ursaos-plasma-theme ursaos-kara ursaos-desktop-plasma
      ursaos-desktop-hyprland ursaos-files ursaos-taiga-boot ursaos-taiga-installer
    )
    for package in "${all_repo_packages[@]}"; do
      matches=( "${package}"-*.pkg.tar.zst "${package}"-*.pkg.tar.xz )
      [[ ${#matches[@]} -gt 0 ]] || continue
      latest="$(printf '%s\n' "${matches[@]}" | sort -V | tail -n 1)"
      pkgs+=("${latest}")
    done
    [[ ${#pkgs[@]} -gt 0 ]] || die "no ursaos-*.pkg.tar.* in ${HOST_REPO}"
    mapfile -t pkgs < <(printf '%s\n' "${pkgs[@]}" | sort -V)
    rm -f ursaos.db* ursaos.files*
    repo-add -q ursaos.db.tar.zst "${pkgs[@]}"
  )

  for p in "${packages[@]}"; do
    local hits=( "${HOST_REPO}/${p}"-*.pkg.tar.* )
    [[ ${#hits[@]} -gt 0 ]] || die "missing ${p} in ${HOST_REPO}"
    local latest
    echo "    $(printf '%s\n' "${hits[@]}" | sort -V | tail -n 1 | xargs -r basename)"
  done
}

validate_installer_runtime() {
  shopt -s nullglob
  local matches=( "${HOST_REPO}/ursaos-installer-"*.pkg.tar.zst \
                  "${HOST_REPO}/ursaos-installer-"*.pkg.tar.xz )
  [[ ${#matches[@]} -gt 0 ]] || die "missing ursaos-installer runtime package"

  local latest temp_dir missing module expected_python_soname
  latest="$(printf '%s\n' "${matches[@]}" | sort -V | tail -n 1)"
  temp_dir="$(mktemp -d /var/tmp/ursaos-installer-runtime.XXXXXX)"
  bsdtar -xf "${latest}" -C "${temp_dir}"
  # Calamares can compile successfully while silently omitting optional
  # modules. Its main executable still passes ldd in that state, but the live
  # installer then fails at startup with e.g. "partition@partition". Require
  # the modules that the UrsaOS configuration actually invokes.
  for module in \
    'partition/libcalamares_viewmodule_partition.so' \
    'bootloader/main.py'; do
    [[ -e "${temp_dir}/usr/lib/calamares/modules/${module}" ]] || {
      rm -rf "${temp_dir}"
      die "$(basename "${latest}") is missing required Calamares module '${module}'; rebuild ursaos-installer with all build dependencies"
    }
  done

  # /usr/bin/calamares obtains the Python ABI indirectly through
  # libcalamares, so ldd on the executable alone cannot catch an old Python
  # link. Refuse an installer built for a different host Python before it can
  # enter the ISO.
  expected_python_soname="$(python -c 'import sys; print(f"libpython{sys.version_info.major}.{sys.version_info.minor}.so.1.0")')"
  if ! readelf -d "${temp_dir}/usr/lib/libcalamares.so.3.4" | grep -Fq "Shared library: [${expected_python_soname}]"; then
    rm -rf "${temp_dir}"
    die "$(basename "${latest}") links libcalamares against the wrong Python ABI; rebuild ursaos-installer"
  fi

  # The package intentionally contains the executable and modules, while
  # libcalamares and libcalamaresui are provided by Arch's separate
  # `calamares` package when pacman builds the live root. Checking an extracted
  # archive therefore must not reject those two expected cross-package links.
  # All other unresolved links are real packaging failures.
  missing="$(
    {
      ldd "${temp_dir}/usr/bin/calamares"
      find "${temp_dir}/usr/lib/calamares/modules" -type f -name '*.so' -exec ldd {} +
    } 2>/dev/null | awk '/not found/ && $1 !~ /^libcalamares(ui)?\.so/ { print }' | sort -u
  )"
  rm -rf "${temp_dir}"

  if [[ -n "${missing}" ]]; then
    printf '%s\n' "${missing}" >&2
    die "${latest##*/} has unresolved runtime libraries; rebuild it before the ISO"
  fi
  echo "==> Calamares runtime links are complete: ${latest##*/}"
}

inject_build_repo() {
  local abs_repo
  abs_repo="$(cd "${HOST_REPO}" && pwd)"
  if grep -q 'BEGIN URSAOS_LOCAL_REPO' "${PACMAN_CONF}"; then
    sed -i '/# BEGIN URSAOS_LOCAL_REPO/,/# END URSAOS_LOCAL_REPO/d' "${PACMAN_CONF}"
    while [[ -s "${PACMAN_CONF}" && -z "$(tail -n 1 "${PACMAN_CONF}")" ]]; do
      sed -i '$d' "${PACMAN_CONF}"
    done
  fi
  cat >> "${PACMAN_CONF}" << EOF

# BEGIN URSAOS_LOCAL_REPO
# Host path only — for installing ursaos-* into the live image during mkarchiso.
[ursaos]
SigLevel = Optional TrustAll
Server = file://${abs_repo}
# END URSAOS_LOCAL_REPO
EOF
  echo "==> pacman.conf [ursaos] -> file://${abs_repo}"
}

stage_live_repo() {
  echo "==> Staging latest metapackages at /${LIVE_REPO_REL}"
  rm -rf "${LIVE_REPO}"
  mkdir -p "${LIVE_REPO}"
  shopt -s nullglob

  local packages=("${EDITION_PACKAGES[@]}")

  local package
  for package in "${packages[@]}"; do
    local matches=( "${HOST_REPO}/${package}"-*.pkg.tar.zst "${HOST_REPO}/${package}"-*.pkg.tar.xz )
    [[ ${#matches[@]} -gt 0 ]] || die "missing ${package} while staging live repo"
    local latest
    latest="$(printf '%s\n' "${matches[@]}" | sort -V | tail -n 1)"
    cp -a "${latest}" "${LIVE_REPO}/"
  done

  (
    cd "${LIVE_REPO}"
    local live_packages=( ./*.pkg.tar.zst ./*.pkg.tar.xz )
    [[ ${#live_packages[@]} -gt 0 ]] \
      || die "no packages staged for the ${EDITION} live repository"
    repo-add -q ursaos.db.tar.zst "${live_packages[@]}"
  )
  ls -lh "${LIVE_REPO}"
}

stage_grub_theme() {
  [[ -d "${ROOT}/packages/pkgbuilds/ursaos-base/grub-theme" ]] \
    || die "missing GRUB theme source: packages/pkgbuilds/ursaos-base/grub-theme"
  [[ -r "${ROOT}/packages/pkgbuilds/ursaos-base/grub-theme/theme.txt" ]] \
    || die "missing GRUB theme file: packages/pkgbuilds/ursaos-base/grub-theme/theme.txt"
  [[ -r "${ROOT}/packages/pkgbuilds/ursaos-base/grub-theme/background.png" ]] \
    || die "missing GRUB theme background: packages/pkgbuilds/ursaos-base/grub-theme/background.png"
  rm -rf "${GRUB_THEME_DIR}"
  install -d "${GRUB_THEME_DIR}"
  cp -a "${ROOT}/packages/pkgbuilds/ursaos-base/grub-theme/." \
    "${GRUB_THEME_DIR}/"
  echo "==> Staged UrsaOS GRUB theme"
}

ensure_package_list() {
  local packages=("${EDITION_PACKAGES[@]}")

  local package
  for package in "${packages[@]}"; do
    if ! grep -qxF "${package}" "${PROFILE}/packages.x86_64"; then
      echo "${package}" >> "${PROFILE}/packages.x86_64"
      echo "==> Added ${package} to packages.x86_64"
    fi
  done
  sort -u -o "${PROFILE}/packages.x86_64" "${PROFILE}/packages.x86_64"
}

if [[ "${EDITION}" == taiga ]]; then
  apply_taiga_delta
else
  apply_plasma_delta
fi
ensure_ursaos_packages
if [[ "${EDITION}" == plasma ]]; then
  validate_installer_runtime
fi
inject_build_repo
stage_live_repo
ensure_package_list
if [[ "${EDITION}" == plasma ]]; then
  stage_grub_theme
fi

mkdir -p "${WORK_DIR}" "${OUT_DIR}"

FSTYPE="$(findmnt -n -o FSTYPE --target "${WORK_DIR}" 2>/dev/null || true)"
case "${FSTYPE}" in
  nfs|nfs4|cifs|smb3|fuse.sshfs)
    echo "warning: work dir is on ${FSTYPE} (${WORK_DIR}). Prefer local disk." >&2
    ;;
esac

echo "==> UrsaOS ${EDITION} ISO build"
echo "    edition: ${EDITION}"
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

latest_iso="$(find "${OUT_DIR}" -maxdepth 1 -type f -name '*.iso' \
  -printf '%T@ %p\n' | sort -n | tail -n 1 | cut -d' ' -f2-)"
[[ -n "${latest_iso}" ]] || die "mkarchiso completed but no ISO was found in ${OUT_DIR}"
(
  cd "${OUT_DIR}"
  sha256sum "${latest_iso##*/}" > "${latest_iso##*/}.sha256"
)
echo "==> SHA-256: ${latest_iso}.sha256"
cat "${latest_iso}.sha256"

echo
echo "==> Done. Images in: ${OUT_DIR}"
ls -lh "${OUT_DIR}"/*.iso 2>/dev/null || ls -lh "${OUT_DIR}"
echo
if [[ "${EDITION}" == taiga ]]; then
  echo "    Installer: ursaos-taiga-install on tty1"
else
  echo "    Live: Plasma as user 'ursa'; Calamares in the app launcher"
fi
echo "    Repo: custom UrsaOS packages in /${LIVE_REPO_REL}/"
