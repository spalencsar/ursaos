"""UrsaOS archinstall profile.

Loaded by archinstall via profile_config.profile.path.
Installs base tools and the local ursaos-base package from the live ISO repo.
"""

from __future__ import annotations

import shutil
from pathlib import Path

from archinstall.default_profiles.profile import Profile, ProfileType
from archinstall.lib.installer import Installer
from archinstall.lib.log import error, info, warn


LIVE_REPO = Path('/srv/ursaos/repo')


class UrsaOSProfile(Profile):
	def __init__(self) -> None:
		super().__init__(
			'UrsaOS',
			ProfileType.Minimal,
			packages=[
				'networkmanager',
				'sudo',
				'vim',
				'nano',
				'git',
				'fastfetch',
				'htop',
			],
			services=[
				'NetworkManager',
			],
		)

	def install(self, install_session: Installer) -> None:
		info('Installing UrsaOS base packages…')
		if self.packages:
			install_session.add_additional_packages(self.packages)
		if self.services:
			install_session.enable_service(self.services)

	def post_install(self, install_session: Installer) -> None:
		"""Install ursaos-base and rebrand bootloader titles (archinstall writes Arch Linux)."""
		info('Applying ursaos-base from live repository…')

		if not LIVE_REPO.is_dir():
			warn(f'Live repo missing at {LIVE_REPO}; skipping ursaos-base package')
			self._fallback_branding(install_session)
			self._rebrand_bootloader(install_session)
			return

		pkgs = sorted(LIVE_REPO.glob('ursaos-base-*.pkg.tar.zst'))
		if not pkgs:
			warn(f'No ursaos-base package in {LIVE_REPO}; skipping package install')
			self._fallback_branding(install_session)
			self._rebrand_bootloader(install_session)
			return

		pkg = pkgs[-1]
		dest_dir = install_session.target / 'root'
		dest_dir.mkdir(parents=True, exist_ok=True)
		dest = dest_dir / pkg.name
		shutil.copy2(pkg, dest)
		info(f'Installing {pkg.name} into target…')

		try:
			install_session.arch_chroot(f'pacman -U --noconfirm /root/{pkg.name}')
		except Exception as exc:  # noqa: BLE001
			error(f'Failed to install ursaos-base: {exc}')
			self._fallback_branding(install_session)
			self._rebrand_bootloader(install_session)
			return

		hostname = install_session.target / 'etc' / 'hostname'
		if not hostname.exists() or not hostname.read_text(encoding='utf-8').strip():
			hostname.write_text('ursaos\n', encoding='utf-8')

		# Package post_install already ran apply-branding; re-run so boot entries
		# created by archinstall (before the package) are definitely rewritten.
		try:
			install_session.arch_chroot('/usr/bin/ursaos-apply-branding')
		except Exception as exc:  # noqa: BLE001
			warn(f'ursaos-apply-branding failed: {exc}; trying host-side rebrand')
			self._rebrand_bootloader(install_session)

		info('ursaos-base installed (ID=ursaos, boot menu titles → UrsaOS)')

	def _rebrand_bootloader(self, install_session: Installer) -> None:
		"""Rewrite Arch Linux titles under the target (host-side, no chroot needed)."""
		root = install_session.target
		replaced = 0

		for entries in (
			root / 'boot/loader/entries',
			root / 'efi/loader/entries',
			root / 'boot/efi/loader/entries',
		):
			if not entries.is_dir():
				continue
			for conf in entries.glob('*.conf'):
				text = conf.read_text(encoding='utf-8', errors='replace')
				new = text.replace('Arch Linux', 'UrsaOS')
				if new != text:
					conf.write_text(new, encoding='utf-8')
					replaced += 1
					info(f'Rebranded boot entry: {conf.relative_to(root)}')

		grub_default = root / 'etc/default/grub'
		if grub_default.is_file():
			text = grub_default.read_text(encoding='utf-8', errors='replace')
			if 'GRUB_DISTRIBUTOR=' in text:
				import re

				new = re.sub(
					r'^GRUB_DISTRIBUTOR=.*$',
					'GRUB_DISTRIBUTOR="UrsaOS"',
					text,
					flags=re.MULTILINE,
				)
			else:
				new = text.rstrip() + '\nGRUB_DISTRIBUTOR="UrsaOS"\n'
			if new != text:
				grub_default.write_text(new, encoding='utf-8')
				replaced += 1
				info('Set GRUB_DISTRIBUTOR=UrsaOS')
				try:
					install_session.arch_chroot('grub-mkconfig -o /boot/grub/grub.cfg')
				except Exception:  # noqa: BLE001
					pass

		for limine in (
			root / 'boot/limine.conf',
			root / 'boot/limine/limine.conf',
		):
			if limine.is_file():
				text = limine.read_text(encoding='utf-8', errors='replace')
				new = text.replace('Arch Linux', 'UrsaOS')
				if new != text:
					limine.write_text(new, encoding='utf-8')
					replaced += 1

		if replaced:
			info(f'Bootloader rebranding touched {replaced} file(s)')
		else:
			warn('No bootloader title files found to rebrand (check ESP mount)')

	def _fallback_branding(self, install_session: Installer) -> None:
		"""Minimal branding if the package cannot be installed."""
		src = Path('/usr/share/ursaos/branding/os-release')
		# After a partial package unpack, branding may already be on the target
		if not src.is_file():
			src_tgt = install_session.target / 'usr/share/ursaos/branding/os-release'
			if src_tgt.is_file():
				src = src_tgt
			else:
				warn('No branding payload available for fallback')
				return
		info('Applying fallback branding files…')
		payload = src.read_text(encoding='utf-8')
		payload = payload.replace('UrsaOS (live)', 'UrsaOS')
		target_lib = install_session.target / 'usr' / 'lib' / 'os-release'
		target_lib.parent.mkdir(parents=True, exist_ok=True)
		target_lib.write_text(payload, encoding='utf-8')
		etc = install_session.target / 'etc' / 'os-release'
		if etc.exists() or etc.is_symlink():
			etc.unlink()
		etc.symlink_to('../usr/lib/os-release')
