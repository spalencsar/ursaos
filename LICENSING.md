# Licensing

Unless a file states otherwise, original UrsaOS source code, configuration,
documentation and artwork in this repository are licensed under the
[GNU General Public License version 3 or later](LICENSE)
(`GPL-3.0-or-later`).

UrsaOS is assembled from independently maintained software. Those components
retain their own copyright and license terms:

- Arch Linux packages keep the licenses declared by their maintainers.
- Calamares is downloaded while building `ursaos-installer` and is likewise
  distributed under `GPL-3.0-or-later`.
- Plasma / KDE components, Niri, Dank Material Shell, the Linux kernel and
  other upstream projects keep their respective licenses.
- `ursaos-paru` builds the unmodified Paru release source under
  `GPL-3.0-or-later`; its upstream license text is installed below
  `/usr/share/licenses/`.
- `ursaos-bearhub` builds a pinned BearHub upstream release under the Zlib
  license and installs its upstream license text below `/usr/share/licenses/`.
- `ursaos-bearwave` builds a pinned BearWave upstream release under
  `GPL-3.0-or-later`, retains the upstream product identity and installs its
  license text below `/usr/share/licenses/`.
- `ursaos-icons-beautysolar` packages the pinned BeautySolar mirror under
  `GPL-3.0-only`, retains the original BeautySolar name and authorship, and
  installs its upstream license below `/usr/share/licenses/`.
- `ursaos-plasma-theme` and `ursaos-desktop-plasma` ship UrsaOS-curated Plasma
  look assets and configuration; third-party theme material (for example
  Sweet-based Plasma style, BonaFides Aurorae decoration, Layan-derived
  cursors) retains its upstream authorship and license notices as packaged.
- `ursaos-kara` packages the upstream Kara workspace-pager plasmoid and retains
  its upstream license and identity (`org.dhruv8sh.kara`).
- `ursaos-dms-shell` (including its matching DankGreeter wrapper),
  `ursaos-dsearch` and `ursaos-dankcalendar` package
  pinned Avenge Media releases under the MIT license, retain their upstream
  copyright notices and install those notices below `/usr/share/licenses/`.
  They belong to the retired Niri archive and are not part of active Taiga
  development or the legacy Plasma Beta 3 payload.
- A package's `PKGBUILD` license metadata describes the installed package
  payload and may differ when third-party material uses another license.

The UrsaOS name and visual identity identify this project. The GPL does not
grant permission to misrepresent modified or unrelated software as an
official UrsaOS release.

When adding third-party material, include its copyright and license notice,
and do not replace upstream licensing with the UrsaOS repository license.
