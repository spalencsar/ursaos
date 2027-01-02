#!/usr/bin/env bash
# Sign and publish the newest UrsaOS Taiga packages to repo.ursaos.dev.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE_REPO="${ROOT}/packages/repo"
STAGE="${URSAOS_PUBLIC_REPO_STAGE:-/var/tmp/ursaos-public-repo/x86_64}"
REMOTE_HOST="${URSAOS_REPO_SFTP_HOST:-hosting}"
REMOTE_ROOT="${URSAOS_REPO_SFTP_ROOT:-/srv/www/repo.ursaos.dev/index/public}"
SIGNING_KEY="${URSAOS_REPO_SIGNING_KEY:-50585A5A4E4CD873CA5082E89B68D258BDA39AB3}"
PACKAGES=(
  ursaos-keyring
  ursaos-paru
  ursaos-bearwave
  ursaos-base
  ursaos-update
  ursaos-taiga-boot
  ursaos-taiga-installer
  ursaos-desktop-hyprland
  hyprland-plugin-hyprbars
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

command -v gpg >/dev/null || die "gpg not found"
command -v repo-add >/dev/null || die "repo-add not found (install pacman-contrib)"
command -v sftp >/dev/null || die "sftp not found"
[[ -d "${SOURCE_REPO}" ]] || die "missing ${SOURCE_REPO}"

rm -rf "${STAGE}"
mkdir -p "${STAGE}"

for package in "${PACKAGES[@]}"; do
  shopt -s nullglob
  matches=(
    "${SOURCE_REPO}/${package}"-*.pkg.tar.zst
    "${SOURCE_REPO}/${package}"-*.pkg.tar.xz
  )
  shopt -u nullglob
  [[ ${#matches[@]} -gt 0 ]] || die "missing ${package}; build packages first"
  latest="$(printf '%s\n' "${matches[@]}" | sort -V | tail -n 1)"
  cp -a "${latest}" "${STAGE}/"
done

gpg --batch --yes --armor --export "${SIGNING_KEY}" \
  > "${STAGE}/ursaos-repo-key.asc"
[[ -s "${STAGE}/ursaos-repo-key.asc" ]] || die "could not export repository key"

mapfile -t package_files < <(
  find "${STAGE}" -maxdepth 1 -type f -name '*.pkg.tar.*' ! -name '*.sig' -print \
    | sort -V
)
for package_file in "${package_files[@]}"; do
  gpg --batch --yes --local-user "${SIGNING_KEY}" \
    --detach-sign "${package_file}"
  gpg --batch --verify "${package_file}.sig" "${package_file}"
done

(
  cd "${STAGE}"
  package_names=()
  for package_file in "${package_files[@]}"; do
    package_names+=("${package_file##*/}")
  done
  repo-add --sign --key "${SIGNING_KEY}" ursaos.db.tar.zst "${package_names[@]}"
)

gpg --batch --verify "${STAGE}/ursaos.db.tar.zst.sig" \
  "${STAGE}/ursaos.db.tar.zst"

batch_file="$(mktemp /var/tmp/ursaos-repo-sftp.XXXXXX)"
trap 'rm -f "${batch_file}"' EXIT
{
  printf '%s\n' "-mkdir ${REMOTE_ROOT}/x86_64"
  printf 'put %s %s/ursaos-repo-key.asc\n' \
    "${STAGE}/ursaos-repo-key.asc" "${REMOTE_ROOT}"
  for package_file in "${package_files[@]}"; do
    printf 'put %s %s/x86_64/%s\n' \
      "${package_file}" "${REMOTE_ROOT}" "${package_file##*/}"
    printf 'put %s.sig %s/x86_64/%s.sig\n' \
      "${package_file}" "${REMOTE_ROOT}" "${package_file##*/}"
  done
  for name in ursaos.db.tar.zst ursaos.db.tar.zst.sig \
              ursaos.files.tar.zst ursaos.files.tar.zst.sig; do
    [[ -e "${STAGE}/${name}" ]] || continue
    printf 'put %s %s/x86_64/%s\n' \
      "${STAGE}/${name}" "${REMOTE_ROOT}" "${name}"
  done
  printf 'put %s %s/x86_64/ursaos.db\n' \
    "${STAGE}/ursaos.db.tar.zst" "${REMOTE_ROOT}"
  printf 'put %s %s/x86_64/ursaos.db.sig\n' \
    "${STAGE}/ursaos.db.tar.zst.sig" "${REMOTE_ROOT}"
  printf 'put %s %s/x86_64/ursaos.files\n' \
    "${STAGE}/ursaos.files.tar.zst" "${REMOTE_ROOT}"
  if [[ -e "${STAGE}/ursaos.files.tar.zst.sig" ]]; then
    printf 'put %s %s/x86_64/ursaos.files.sig\n' \
      "${STAGE}/ursaos.files.tar.zst.sig" "${REMOTE_ROOT}"
  fi
} > "${batch_file}"

sftp -o RemoteCommand=none -b "${batch_file}" "${REMOTE_HOST}"

echo "==> Published signed repository: https://repo.ursaos.dev/x86_64"
echo "==> Signing key: ${SIGNING_KEY}"
