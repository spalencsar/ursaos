# Archiso Profiles

This repository builds the **UrsaOS Taiga** installer ISO using:

- `archiso/profile/` — shared Archiso base profile
- `archiso/taiga/` — Taiga installer delta (`uefi.systemd-boot`, `timeout 0`,
  `quiet systemd.show_status=false`, `ursaos-taiga-install` on `tty1`, recovery
  console on `tty2`)

The ISO is composed into a temporary local directory by `scripts/build-iso.sh`
and `scripts/validate-profile.sh` so source profiles are never mutated.

Previous Plasma Beta 3 files are archived on branch `archive/plasma-beta3`
(tag `v0.1.0-beta.3`).

```bash
./scripts/validate-profile.sh
sudo ./scripts/build-iso.sh
```
