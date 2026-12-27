#!/usr/bin/env bash
# Boot the latest UrsaOS Taiga ISO (or an installed test disk) in a disposable UEFI QEMU VM.
# Usage:
#   ./scripts/test-taiga-vm.sh [install] [path/to/iso] [--net]
#   ./scripts/test-taiga-vm.sh boot [--net]
#   ./scripts/test-taiga-vm.sh clean
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VM_DIR="${URSAOS_VM_DIR:-/tmp/ursaos-taiga-vm}"
DISK="${VM_DIR}/disk.qcow2"
VARS="${VM_DIR}/OVMF_VARS.fd"
OVMF_CODE="/usr/share/edk2/x64/OVMF_CODE.4m.fd"
OVMF_VARS_SRC="/usr/share/edk2/x64/OVMF_VARS.4m.fd"
DISK_SIZE="${URSAOS_VM_DISK_SIZE:-25G}"
RAM_MB="${URSAOS_VM_RAM_MB:-4096}"
CPUS="${URSAOS_VM_CPUS:-4}"

MODE="install"
ISO=""
USE_NET=0

for arg in "$@"; do
  case "${arg}" in
    install|boot|clean) MODE="${arg}" ;;
    --net) USE_NET=1 ;;
    -h|--help)
      sed -n '2,6p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *) ISO="${arg}" ;;
  esac
done

if [[ "${MODE}" == "clean" ]]; then
  rm -rf "${VM_DIR}"
  echo "Removed ${VM_DIR}"
  exit 0
fi

for cmd in qemu-system-x86_64 qemu-img; do
  command -v "${cmd}" >/dev/null || { echo "Missing required command: ${cmd}" >&2; exit 1; }
done
for file in "${OVMF_CODE}" "${OVMF_VARS_SRC}"; do
  [[ -r "${file}" ]] || { echo "Missing OVMF firmware: ${file}" >&2; exit 1; }
done

NET_ARGS=(-nic none)
if [[ "${USE_NET}" -eq 1 ]]; then
  NET_ARGS=(-nic user,model=virtio-net-pci)
fi

QEMU_BASE=(
  qemu-system-x86_64
  -enable-kvm
  -machine q35
  -cpu host
  -m "${RAM_MB}"
  -smp "${CPUS}"
  -drive "if=pflash,format=raw,readonly=on,file=${OVMF_CODE}"
  -drive "if=pflash,format=raw,file=${VARS}"
  -drive "file=${DISK},if=virtio,format=qcow2"
  -vga virtio
  "${NET_ARGS[@]}"
)

if [[ "${MODE}" == "boot" ]]; then
  [[ -f "${DISK}" && -f "${VARS}" ]] || {
    echo "No installed VM found at ${VM_DIR}. Run './scripts/test-taiga-vm.sh' first." >&2
    exit 1
  }
  echo "==> Booting installed Taiga disk: ${DISK}"
  exec "${QEMU_BASE[@]}"
fi

if [[ -z "${ISO}" ]]; then
  ISO="$(ls -1t "${ROOT}"/out/ursaos-taiga-*-x86_64.iso 2>/dev/null | head -n 1 || true)"
fi
[[ -n "${ISO}" && -r "${ISO}" ]] || {
  echo "No Taiga ISO found in ${ROOT}/out/. Build it with: sudo ./scripts/build-iso.sh taiga" >&2
  exit 1
}

rm -rf "${VM_DIR}"
mkdir -p "${VM_DIR}"
cp "${OVMF_VARS_SRC}" "${VARS}"
qemu-img create -f qcow2 "${DISK}" "${DISK_SIZE}" >/dev/null

echo "==> Starting disposable Taiga installer VM"
echo "    ISO:  ${ISO}"
echo "    Disk: ${DISK} (${DISK_SIZE})"
echo "    Net:  $([[ "${USE_NET}" -eq 1 ]] && echo 'user NAT' || echo 'none (offline test)')"
echo "    Tip:  after install, run: ./scripts/test-taiga-vm.sh boot"
exec "${QEMU_BASE[@]}" -cdrom "${ISO}" -boot d
