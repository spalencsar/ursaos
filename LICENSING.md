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
- Niri, Dank Material Shell, the Linux kernel and other upstream projects keep
  their respective licenses.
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
- `ursaos-dms-shell` (including its matching DankGreeter wrapper),
  `ursaos-dsearch` and `ursaos-dankcalendar` package
  pinned Avenge Media releases under the MIT license, retain their upstream
  copyright notices and install those notices below `/usr/share/licenses/`.
- A package's `PKGBUILD` license metadata describes the installed package
  payload and may differ when third-party material uses another license.

The UrsaOS name and visual identity identify this project. The GPL does not
grant permission to misrepresent modified or unrelated software as an
official UrsaOS release.

When adding third-party material, include its copyright and license notice,
and do not replace upstream licensing with the UrsaOS repository license.
