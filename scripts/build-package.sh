#!/usr/bin/env bash
# Build one or more UrsaOS Taiga packages and refresh the local package repo.
# Usage:
#   ./scripts/build-package.sh                 # all Taiga packages in order
#   ./scripts/build-package.sh ursaos-base
#   ./scripts/build-package.sh all
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKGBUILDS="${ROOT}/packages/pkgbuilds"
REPO_DIR="${ROOT}/packages/repo"

ALL_PKGS=(
  ursaos-keyring
  ursaos-paru
  ursaos-bearwave
  ursaos-base
  ursaos-update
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
  ursaos-pinentry
  ursaos-opnsense
  ursaos-keepwell
  ursaos-backup
  ursaos-greeter
)

die() { echo "error: $*" >&2; exit 1; }

command -v makepkg >/dev/null || die "makepkg not found (pacman / base-devel)"

build_one() {
  local PKG="$1"
  [[ -d "${PKGBUILDS}/${PKG}" ]] || die "unknown package '${PKG}' (expected ${PKGBUILDS}/${PKG})"

  case "${PKG}" in
    ursaos-paru)
      command -v cargo >/dev/null || die "cargo not found (install: sudo pacman -S cargo)"
      ;;
  esac

  if [[ "${PKG}" == "ursaos-base" && -d "${ROOT}/branding" ]]; then
    cp -f "${ROOT}/branding/os-release" "${PKGBUILDS}/${PKG}/os-release"
    cp -f "${ROOT}/branding/issue" "${PKGBUILDS}/${PKG}/issue"
    cp -f "${ROOT}/branding/lsb-release" "${PKGBUILDS}/${PKG}/lsb-release"
    sed -i 's/ (live)"/"/' "${PKGBUILDS}/${PKG}/os-release" || true
  fi

  local BUILD_DIR
  BUILD_DIR="$(mktemp -d /tmp/ursaos-pkgbuild.XXXXXX)"
  echo "==> Building ${PKG}"
  cp -a "${PKGBUILDS}/${PKG}/." "${BUILD_DIR}/"
  if [[ "${PKG}" == "ursaos-base" && -d "${PKGBUILDS}/ursaos-base/grub-theme" ]]; then
    tar -C "${PKGBUILDS}/ursaos-base" -cf "${BUILD_DIR}/grub-theme.tar" grub-theme
  fi
  (
    cd "${BUILD_DIR}"
    makepkg -f --noconfirm -d
  )

  shopt -s nullglob
  local built=( "${BUILD_DIR}"/*.pkg.tar.zst )
  [[ ${#built[@]} -gt 0 ]] || { rm -rf "${BUILD_DIR}"; die "makepkg produced no package for ${PKG}"; }
  for f in "${built[@]}"; do
    if [[ "$(basename "${f}")" == *-debug-*.pkg.tar.* ]]; then
      echo "    -> skipping debug package $(basename "${f}")"
      continue
    fi
    cp -f "${f}" "${REPO_DIR}/"
    echo "    -> ${REPO_DIR}/$(basename "${f}")"
  done
  rm -rf "${BUILD_DIR}"
}

mkdir -p "${REPO_DIR}"

TARGET="${1:-all}"
if [[ "${TARGET}" == "all" ]]; then
  for p in "${ALL_PKGS[@]}"; do
    build_one "${p}"
  done
else
  build_one "${TARGET}"
fi

# Refresh local file:// repo database with the newest Taiga packages
(
  cd "${REPO_DIR}"
  shopt -s nullglob
  pkgs=()
  for package in "${ALL_PKGS[@]}"; do
    matches=( "${package}"-*.pkg.tar.zst "${package}"-*.pkg.tar.xz )
    [[ ${#matches[@]} -gt 0 ]] || die "missing ${package} while refreshing local repo"
    latest="$(printf '%s\n' "${matches[@]}" | sort -V | tail -n 1)"
    pkgs+=("${latest}")
  done
  mapfile -t pkgs < <(printf '%s\n' "${pkgs[@]}" | sort -V)
  rm -f ursaos.db* ursaos.files* 2>/dev/null || true
  repo-add ursaos.db.tar.zst "${pkgs[@]}"
)

echo
echo "==> Local repo ready: ${REPO_DIR}"
ls -lh "${REPO_DIR}"/*.pkg.tar.zst 2>/dev/null || true
