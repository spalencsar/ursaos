#!/usr/bin/env bash
# Build one or more UrsaOS packages and refresh the local package repo.
# Usage:
#   ./scripts/build-package.sh                 # all packages in order
#   ./scripts/build-package.sh ursaos-base
#   ./scripts/build-package.sh all
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKGBUILDS="${ROOT}/packages/pkgbuilds"
REPO_DIR="${ROOT}/packages/repo"
# Build order matters. The installer is built last because it reuses UrsaOS
# desktop branding at runtime and is only installed into the live image.
ALL_PKGS=(
  ursaos-keyring
  ursaos-yay
  ursaos-paru
  ursaos-bearhub
  ursaos-base
  ursaos-update
  ursaos-desktop-niri
  ursaos-installer
)

die() { echo "error: $*" >&2; exit 1; }

command -v makepkg >/dev/null || die "makepkg not found (pacman / base-devel)"

build_one() {
  local PKG="$1"
  [[ -d "${PKGBUILDS}/${PKG}" ]] || die "unknown package '${PKG}' (expected ${PKGBUILDS}/${PKG})"

  case "${PKG}" in
    ursaos-yay)
      command -v go >/dev/null || die "go not found (install the official Arch package: sudo pacman -S go)"
      ;;
    ursaos-paru)
      command -v cargo >/dev/null || die "cargo not found (install the official Arch package: sudo pacman -S cargo)"
      ;;
    ursaos-bearhub)
      python -c 'import build, installer, setuptools' 2>/dev/null \
        || die "BearHub Python build tools missing (install: sudo pacman -S python-build python-installer python-setuptools python-wheel)"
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
  (
    cd "${BUILD_DIR}"
    # -d: skip dep resolution for local metapackages (ursaos-base not in official repos)
    # Runtime depends are still recorded in the package.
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

# Refresh local file:// repo database
(
  cd "${REPO_DIR}"
  shopt -s nullglob
  pkgs=()
  for f in *.pkg.tar.zst; do
    [[ "${f}" == *-debug-*.pkg.tar.* ]] || pkgs+=("${f}")
  done
  mapfile -t pkgs < <(printf '%s\n' "${pkgs[@]}" | sort -V)
  rm -f ursaos.db* ursaos.files* 2>/dev/null || true
  repo-add ursaos.db.tar.zst "${pkgs[@]}"
)

echo
echo "==> Local repo ready: ${REPO_DIR}"
ls -lh "${REPO_DIR}"/*.pkg.tar.zst 2>/dev/null || true
