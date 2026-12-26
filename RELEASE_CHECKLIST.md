# Release Checklist

UrsaOS is not yet a stable distribution. Use this checklist for development
ISO candidates and future tagged releases.

**Default product line: Plasma** (`sudo ./scripts/build-iso.sh plasma`).
Niri+DMS items apply only when releasing or re-testing the final Beta 2 path.

## Repository

- [ ] Working tree contains only intentional source changes.
- [ ] `CHANGELOG.md`, `README.md` and roadmap status are current.
- [ ] Docs under `docs/` match the active product line (Plasma standard).
- [ ] No credentials, command histories, local paths or private data are staged.
- [ ] Package versions were bumped for changed payloads.
- [ ] The local repo database selects the newest package versions.

## Build

```bash
./scripts/validate-profile.sh
./scripts/build-package.sh all
sudo ./scripts/build-iso.sh plasma
sha256sum out/ursaos-*.iso
```

- [ ] Package and ISO builds complete without unresolved dependencies.
- [ ] Plasma packages present: `ursaos-desktop-plasma`, `ursaos-plasma-theme`,
      `ursaos-kara`, `ursaos-bearhub`, `ursaos-bearwave`.
- [ ] The build trap removes the temporary host repo from `pacman.conf` and
      the staged airootfs repo.
- [ ] ISO and package archives remain outside Git.
- [ ] Publish SHA-256 checksums alongside the ISO.

## Live tests (Plasma)

- [ ] UEFI branded GRUB: German and English entries.
- [ ] Live session is Plasma (not Niri/DMS); SDDM greeter is Qt 6.
- [ ] Kitty is the default terminal and opens Fish with the branded Starship prompt.
- [ ] `ldd /usr/bin/calamares` reports no missing library and the installer opens.
- [ ] NetworkManager controls networking; Plasma NM applet works.
- [ ] BearHub and BearWave are installed and launch from the menu.
- [ ] UrsaOS Aurora look and Kara pager are present for the live user.
- [ ] Safe console starts with `ursaos_console=1` and skips the greeter.

## Installation tests (Plasma)

- [ ] Calamares erase-disk install with Btrfs + Snapper.
- [ ] Installer completes, ISO is ejected and target GRUB loads the kernel.
- [ ] SDDM accepts the created user and starts Plasma Wayland (no blank cursor).
- [ ] Keyboard layout from Calamares is active in Plasma after reboot.
- [ ] The created user has `/usr/bin/fish` as login shell; an unknown command
      produces `pkgfile` package suggestions after its database update.
- [ ] Fish initializes the branded Starship configuration and
      `flatpak --version` succeeds as the created user.
- [ ] Default install contains neither Paru nor an AUR opt-in marker; the
      optional AUR path contains `base-devel` and provides a working
      `paru --version`.
- [ ] Default install contains both `linux` and `linux-lts`, both initramfs
      images exist, and GRUB can read both non-sparse kernel images.
- [ ] Interactive Fish expands `cat` to
      `bat --style header,snip,changes`; `/usr/bin/cat` remains available.
- [ ] Root password behavior matches the installer selection.
- [ ] The fresh target completes an official `pacman` package transaction
      without PGP import prompts or `unknown trust` errors.
- [ ] `pacman-conf --repo-list` contains `multilib` and its database
      synchronizes successfully.
- [ ] `pacman-conf --repo-list` contains `ursaos`; its HTTPS database syncs and
      a downloaded UrsaOS package validates against `ursaos-keyring` without a
      trust prompt.
- [ ] Target includes `ursaos-bearhub` and `ursaos-bearwave` (Plasma depends).
- [ ] `ursaos-update-check.timer` only reports available updates.
- [ ] AUR is not queried without `/etc/ursaos/aur-enabled`; selecting Paru
      enables it and BearHub's AUR backend explicitly.
- [ ] Starting `ursaos-update` manually requests normal sudo authentication;
      no privileged automatic update timer or Pacman sudoers exception is present.
- [ ] Snapper config, cleanup/timeline timers and Btrfs Assistant are present.
- [ ] Timeshift and no-snapshot paths are smoke-tested when changed.
- [ ] The ISO does not contain `bios.syslinux`, a Syslinux directory/package or
      another legacy BIOS boot path.
- [ ] Live installer launcher is absent from the installed desktop / skel.
- [ ] Advanced archinstall fallback is smoke-tested when its profile changes.

## Live / install tests (Niri Beta 2 only)

Use only when building `./scripts/build-iso.sh` without `plasma`:

- [ ] Niri+DMS starts without an automatic terminal.
- [ ] Super+T and DMS `Terminal=true` launch Kitty.
- [ ] DankGreeter accepts the created user and starts **UrsaOS Niri**;
      generic Niri/Hyprland sessions are not offered.
- [ ] Forced greeter failure still reaches `tuigreet`/`agreety` recovery.

## Publication

- [ ] Tag matches the documented release or development milestone.
- [ ] Release notes describe known limitations and untested paths.
- [ ] License, source revision and checksum files are included or linked.
- [ ] The newest supported `ursaos-*` packages and signed databases are
      published at `repo.ursaos.dev` before announcing package updates
      (`./scripts/publish-repo.sh`, including Plasma stack packages).
- [ ] Security and support policies are visible from the repository front page.
