# Release Checklist

UrsaOS is not yet a stable distribution. Use this checklist for development
ISO candidates and future tagged releases.

## Repository

- [ ] Working tree contains only intentional source changes.
- [ ] `CHANGELOG.md`, `README.md` and roadmap status are current.
- [ ] No credentials, command histories, local paths or private data are staged.
- [ ] Package versions were bumped for changed payloads.
- [ ] The local repo database selects the newest package versions.

## Build

```bash
./scripts/validate-profile.sh
./scripts/build-package.sh all
sudo ./scripts/build-iso.sh
sha256sum out/ursaos-*.iso
```

- [ ] Package and ISO builds complete without unresolved dependencies.
- [ ] The build trap removes the temporary host repo from `pacman.conf` and
      the staged airootfs repo.
- [ ] ISO and package archives remain outside Git.
- [ ] Publish SHA-256 checksums alongside the ISO.

## Live tests

- [ ] UEFI branded GRUB: German and English entries.
- [ ] BIOS Syslinux: German and English entries.
- [ ] Niri+DMS starts without an automatic terminal.
- [ ] Super+T and DMS `Terminal=true` launch Kitty; its UrsaOS configuration
      opens Fish with the branded Starship prompt.
- [ ] `ldd /usr/bin/calamares` reports no missing library and the installer opens.
- [ ] NetworkManager controls networking; DMS sees network devices.
- [ ] Safe console starts with `ursaos_console=1` and skips greetd.

## Installation tests

- [ ] Calamares erase-disk install with Btrfs + Snapper.
- [ ] Installer completes, ISO is ejected and target GRUB loads the kernel.
- [ ] tuigreet accepts the created user and starts branded Niri+DMS.
- [ ] The created user has `/usr/bin/fish` as login shell; an unknown command
      produces `pkgfile` package suggestions after its database update.
- [ ] Fish initializes the branded Starship configuration and `yay --version`,
      `paru --version` and `flatpak --version` succeed as the created user.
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
- [ ] `ursaos-update-check.timer` only reports available updates.
- [ ] Starting `ursaos-update` manually requests normal sudo authentication;
  no privileged automatic update timer or Pacman sudoers exception is present.
- [ ] Snapper config, cleanup/timeline timers and Btrfs Assistant are present.
- [ ] Timeshift and no-snapshot paths are smoke-tested when changed.
- [ ] BIOS installation is tested before claiming BIOS support for a release.
- [ ] Advanced archinstall fallback is smoke-tested when its profile changes.

## Publication

- [ ] Tag matches the documented release or development milestone.
- [ ] Release notes describe known limitations and untested paths.
- [ ] License, source revision and checksum files are included or linked.
- [ ] The newest supported `ursaos-*` packages and signed databases are
      published at `repo.ursaos.dev` before announcing package updates.
- [ ] Security and support policies are visible from the repository front page.
