"""UrsaOS Niri edition — archinstall profile.

Installs ursaos-base + ursaos-desktop-niri from /srv/ursaos/repo when present.
Login: greetd + tuigreet → ursaos-niri-session. Desktop shell: DMS (after login).
"""

from __future__ import annotations

import shutil
from pathlib import Path

from archinstall.default_profiles.profile import (
	DisplayServerType,
	Profile,
	ProfileType,
)
from archinstall.lib.installer import Installer
from archinstall.lib.log import error, info, warn
from archinstall.lib.models.users import User


LIVE_REPO = Path('/srv/ursaos/repo')


class UrsaOSNiriProfile(Profile):
	def __init__(self) -> None:
		super().__init__(
			'UrsaOS Niri',
			ProfileType.WindowMgr,
			packages=[
				# Fallback if local metapackage is missing — still get a usable stack
				'fish',
				'pkgfile',
				'niri',
				'dms-shell-niri',
				'polkit',
				'xdg-desktop-portal-gnome',
				'xdg-desktop-portal-gtk',
				'xorg-xwayland',
				'xwayland-satellite',
				'pipewire',
				'pipewire-pulse',
				'wireplumber',
				'matugen',
				'cava',
				'qt6-multimedia',
				'qt6-multimedia-ffmpeg',
				'kitty',
				'firefox',
				'noto-fonts',
				'noto-fonts-emoji',
				'inter-font',
				'ttf-fira-code',
				'wl-clipboard',
				'brightnessctl',
				'greetd',
				'greetd-tuigreet',
			],
			services=[
				'NetworkManager',
				'greetd',
			],
			support_gfx_driver=True,
			display_server=DisplayServerType.Wayland,
		)

	def install(self, install_session: Installer) -> None:
		info('Installing UrsaOS Niri desktop packages…')
		if self.packages:
			install_session.add_additional_packages(self.packages)
		if self.services:
			install_session.enable_service(self.services)
		# Do NOT disable getty here — only after greetd is wired (see post_install).

	def post_install(self, install_session: Installer) -> None:
		self._install_local_packages(install_session)
		self._ensure_greetd(install_session)
		if (install_session.target / 'usr/bin/ursaos-apply-branding').is_file():
			try:
				install_session.arch_chroot('/usr/bin/ursaos-apply-branding')
			except Exception as exc:  # noqa: BLE001
				warn(f'ursaos-apply-branding: {exc}')

	def provision(self, install_session: Installer, users: list[User]) -> None:
		"""Copy Niri/DMS defaults into each created user home."""
		skel_niri = install_session.target / 'etc/skel/.config/niri'
		skel_fish = install_session.target / 'etc/skel/.config/fish'
		skel_kitty = install_session.target / 'etc/skel/.config/kitty'
		skel_starship = install_session.target / 'etc/skel/.config/starship.toml'
		skel_systemd = install_session.target / 'etc/skel/.config/systemd/user'
		skel_dms_state = install_session.target / 'etc/skel/.local/state/DankMaterialShell'

		for user in users:
			home = install_session.target / 'home' / user.username
			if not home.is_dir():
				continue

			if skel_niri.is_dir():
				dest = home / '.config'
				dest.mkdir(parents=True, exist_ok=True)
				niri_dest = dest / 'niri'
				if niri_dest.exists():
					shutil.rmtree(niri_dest)
				shutil.copytree(skel_niri, niri_dest)
				# Start DMS exactly once with the compositor session.
				if skel_systemd.is_dir():
					sys_dest = dest / 'systemd/user'
					if sys_dest.exists():
						shutil.rmtree(sys_dest)
					shutil.copytree(skel_systemd, sys_dest, symlinks=True)
			else:
				self._seed_minimal_config(home)

			if skel_fish.is_dir():
				fish_dest = home / '.config/fish'
				if fish_dest.exists():
					shutil.rmtree(fish_dest)
				fish_dest.parent.mkdir(parents=True, exist_ok=True)
				shutil.copytree(skel_fish, fish_dest)

			if skel_kitty.is_dir():
				kitty_dest = home / '.config/kitty'
				if kitty_dest.exists():
					shutil.rmtree(kitty_dest)
				kitty_dest.parent.mkdir(parents=True, exist_ok=True)
				shutil.copytree(skel_kitty, kitty_dest)

			if skel_starship.is_file():
				starship_dest = home / '.config/starship.toml'
				starship_dest.parent.mkdir(parents=True, exist_ok=True)
				shutil.copy2(skel_starship, starship_dest)

			install_session.arch_chroot(
				f'usermod --shell /usr/bin/fish {user.username}'
			)

			if skel_dms_state.is_dir():
				dms_state_dest = home / '.local/state/DankMaterialShell'
				if dms_state_dest.exists():
					shutil.rmtree(dms_state_dest)
				dms_state_dest.parent.mkdir(parents=True, exist_ok=True)
				shutil.copytree(skel_dms_state, dms_state_dest)

			install_session.arch_chroot(
				f'chown -R {user.username}:{user.username} '
				f'/home/{user.username}/.config /home/{user.username}/.local'
			)
			# Ensure user systemd sees the units (harmless if session not running yet)
			try:
				install_session.arch_chroot(
					f'su - {user.username} -c "systemctl --user daemon-reload" 2>/dev/null || true'
				)
			except Exception:  # noqa: BLE001
				pass
			info(f'Provisioned Niri+DMS config for user {user.username}')

	def _install_local_packages(self, install_session: Installer) -> None:
		if not LIVE_REPO.is_dir():
			warn(f'Live repo missing at {LIVE_REPO}; using repo packages only')
			return

		for pattern in ('ursaos-base-*.pkg.tar.zst', 'ursaos-desktop-niri-*.pkg.tar.zst'):
			pkgs = sorted(LIVE_REPO.glob(pattern))
			if not pkgs:
				warn(f'No package matching {pattern} in live repo')
				continue
			pkg = pkgs[-1]
			dest_dir = install_session.target / 'root'
			dest_dir.mkdir(parents=True, exist_ok=True)
			dest = dest_dir / pkg.name
			shutil.copy2(pkg, dest)
			info(f'Installing {pkg.name}…')
			try:
				install_session.arch_chroot(f'pacman -U --noconfirm /root/{pkg.name}')
			except Exception as exc:  # noqa: BLE001
				error(f'Failed to install {pkg.name}: {exc}')

		hostname = install_session.target / 'etc' / 'hostname'
		if not hostname.exists() or not hostname.read_text(encoding='utf-8').strip():
			hostname.write_text('ursaos\n', encoding='utf-8')

	def _ensure_greetd(self, install_session: Installer) -> None:
		"""Wire greetd so multi-user.target actually presents a login."""
		root = install_session.target
		cfg = root / 'etc/greetd/config.toml'
		pkg_cfg = root / 'usr/share/ursaos/greetd/config.toml'
		cfg.parent.mkdir(parents=True, exist_ok=True)
		if pkg_cfg.is_file():
			cfg.write_text(pkg_cfg.read_text(encoding='utf-8'), encoding='utf-8')
		else:
			cfg.write_text(
				'[terminal]\n'
				'vt = 1\n\n'
				'[default_session]\n'
				'user = "greeter"\n'
				'command = "ursaos-greeter"\n',
				encoding='utf-8',
			)

		# Manual enable — reliable inside chroot
		wants = root / 'etc/systemd/system/multi-user.target.wants'
		wants.mkdir(parents=True, exist_ok=True)
		unit = root / 'usr/lib/systemd/system/greetd.service'
		if unit.is_file():
			link = wants / 'greetd.service'
			if link.exists() or link.is_symlink():
				link.unlink()
			link.symlink_to('/usr/lib/systemd/system/greetd.service')
			info('Enabled greetd.service for multi-user.target')
		else:
			warn('greetd.service unit missing — login may hang at multi-user')

		# Only drop getty after greetd is enabled
		if (wants / 'greetd.service').is_symlink():
			try:
				install_session.disable_service(['getty@tty1'])
			except Exception as exc:  # noqa: BLE001
				warn(f'disable getty@tty1: {exc}')
			getty_wants = root / 'etc/systemd/system/getty.target.wants/getty@tty1.service'
			if getty_wants.exists() or getty_wants.is_symlink():
				getty_wants.unlink()

		try:
			install_session.enable_service(['greetd'])
		except Exception as exc:  # noqa: BLE001
			warn(f'systemctl enable greetd: {exc}')

		info('Login: greetd → ursaos-greeter → ursaos-niri-session')

	def _seed_minimal_config(self, home: Path) -> None:
		"""Last-resort: wants-link for DMS + empty niri config dir."""
		niri_dir = home / '.config/niri/dms'
		niri_dir.mkdir(parents=True, exist_ok=True)
		wants = home / '.config/systemd/user/niri.service.wants'
		wants.mkdir(parents=True, exist_ok=True)
		link = wants / 'dms.service'
		if not link.exists():
			link.symlink_to('/usr/lib/systemd/user/dms.service')
