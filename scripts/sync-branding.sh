#!/usr/bin/env bash
# Sync top-level branding/ into ursaos-base package sources.
# Do NOT copy branding into airootfs/usr/share/ursaos/branding — that path is
# owned by the ursaos-base package and conflicts during pacstrap.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="${ROOT}/branding"
PKG="${ROOT}/packages/pkgbuilds/ursaos-base"
LIVE_BRANDING="${ROOT}/archiso/profile/airootfs/usr/share/ursaos/branding"

[[ -d "${SRC}" ]] || { echo "error: missing ${SRC}" >&2; exit 1; }

# Guard: remove any leftover overlay branding (package owns these files)
if [[ -d "${LIVE_BRANDING}" ]]; then
  echo "Removing overlay branding (owned by ursaos-base package): ${LIVE_BRANDING}"
  rm -rf "${LIVE_BRANDING}"
fi

# Live hostname only (not package-owned)
printf 'ursaos-live\n' > "${ROOT}/archiso/profile/airootfs/etc/hostname"

# Package sources (installed + live systems get branding via the package)
if [[ -d "${PKG}" ]]; then
  cp -f "${SRC}/os-release" "${PKG}/os-release"
  cp -f "${SRC}/issue" "${PKG}/issue"
  cp -f "${SRC}/lsb-release" "${PKG}/lsb-release"
  echo "Branding synced -> ${PKG}/"
else
  echo "warning: ${PKG} missing; only cleaned overlay branding" >&2
fi
