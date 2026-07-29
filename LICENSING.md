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
- The `ursaos-yay` and `ursaos-paru` packages build the unmodified Yay and Paru
  release sources under `GPL-3.0-or-later`; their upstream license texts are
  installed below `/usr/share/licenses/`.
- `ursaos-bearhub` builds a pinned BearHub upstream release under the Zlib
  license and installs its upstream license text below `/usr/share/licenses/`.
- A package's `PKGBUILD` license metadata describes the installed package
  payload and may differ when third-party material uses another license.

The UrsaOS name and visual identity identify this project. The GPL does not
grant permission to misrepresent modified or unrelated software as an
official UrsaOS release.

When adding third-party material, include its copyright and license notice,
and do not replace upstream licensing with the UrsaOS repository license.
