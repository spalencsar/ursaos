#!/usr/bin/env bash
# Build one or more UrsaOS packages and refresh the local package repo.
# Usage:
#   ./scripts/build-package.sh                 # all packages in order
#   ./scripts/build-package.sh ursaos-base
#   ./scripts/build-package.sh ursaos-desktop-plasma
#   ./scripts/build-package.sh all
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PKGBUILDS="${ROOT}/packages/pkgbuilds"
REPO_DIR="${ROOT}/packages/repo"
# Build order matters. Shared branding is built before the Niri desktop;
# the desktop-independent installer is built last and installed only in live images.
ALL_PKGS=(
  ursaos-keyring
  ursaos-paru
  ursaos-bearhub
  ursaos-icons-beautysolar
  ursaos-dms-shell
  ursaos-dsearch
  ursaos-dankcalendar
  ursaos-bearwave
  ursaos-base
  ursaos-update
  ursaos-desktop-niri
  ursaos-installer
)
OPTIONAL_DESKTOP_PKGS=(
  ursaos-plasma-theme
  ursaos-kara
  ursaos-desktop-plasma
)

die() { echo "error: $*" >&2; exit 1; }

command -v makepkg >/dev/null || die "makepkg not found (pacman / base-devel)"

build_one() {
  local PKG="$1"
  [[ -d "${PKGBUILDS}/${PKG}" ]] || die "unknown package '${PKG}' (expected ${PKGBUILDS}/${PKG})"

  case "${PKG}" in
    ursaos-base)
      [[ -r /usr/share/grub/unicode.pf2 ]] || die "GRUB font missing (install the official Arch package: sudo pacman -S grub)"
      ;;
    ursaos-paru)
      command -v cargo >/dev/null || die "cargo not found (install the official Arch package: sudo pacman -S cargo)"
      ;;
    ursaos-bearhub)
      python -c 'import build, installer, setuptools' 2>/dev/null \
        || die "BearHub Python build tools missing (install: sudo pacman -S python-build python-installer python-setuptools python-wheel)"
      ;;
    ursaos-installer)
      pacman -Q kpmcore >/dev/null 2>&1 \
        || die "KPMcore missing; Calamares would be built without its partition module (install: sudo pacman -S kpmcore)"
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
  if [[ "${PKG}" == "ursaos-base" ]]; then
    install -Dm644 \
      "${ROOT}/packages/pkgbuilds/ursaos-desktop-niri/artwork/ursaos-logo.png" \
      "${BUILD_DIR}/ursaos-logo.png"
    tar -C "${ROOT}/packages/pkgbuilds/ursaos-base" \
      -cf "${BUILD_DIR}/grub-theme.tar" grub-theme
  fi
  if [[ "${PKG}" == "ursaos-desktop-niri" ]]; then
    # The public wallpaper originals live in assets/. Stage them into the
    # isolated makepkg tree while keeping the package artwork directory small.
    install -Dm644 "${ROOT}/assets/ursaos_greet_one.jpg" \
      "${BUILD_DIR}/artwork/ursaos_greet_one.jpg"
    install -Dm644 "${ROOT}/assets/ursaos_greet_two.jpg" \
      "${BUILD_DIR}/artwork/ursaos_greet_two.jpg"
    install -Dm644 "${ROOT}/assets/ursaos_greet_three.jpg" \
      "${BUILD_DIR}/artwork/ursaos_greet_three.jpg"
  fi
  if [[ "${PKG}" == "ursaos-desktop-plasma" ]]; then
    # Keep the public wallpaper original canonical in assets/, but stage it
    # into makepkg's isolated source tree just like the Niri desktop package.
    install -Dm644 "${ROOT}/assets/ursaos_greet_three.jpg" \
      "${BUILD_DIR}/ursaos_greet_three.jpg"
  fi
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
  repo_packages=( "${ALL_PKGS[@]}" )
  for package in "${OPTIONAL_DESKTOP_PKGS[@]}"; do
    matches=( "${package}"-*.pkg.tar.zst "${package}"-*.pkg.tar.xz )
    [[ ${#matches[@]} -gt 0 ]] && repo_packages+=( "${package}" )
  done

  for package in "${repo_packages[@]}"; do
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
