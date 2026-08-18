# UrsaOS Plasma-ISO – Schritt-für-Schritt-Anleitung

Dieses Dokument beschreibt den **Archiso-Delta- und Build-Weg** für die
Plasma-Live-ISO. Die produktseitige Desktop-Beschreibung steht in
[`desktop-plasma.md`](desktop-plasma.md).

## 1. Aktueller Stand

**Plasma ist die Standard-Desktoplinie** (Beta 3+). Niri + DMS war die letzte
Beta-2-Ausgabe und wird nicht mehr als Produktlinie weiterentwickelt.

```text
UrsaOS (aktiv)  → Plasma + SDDM + UrsaOS Aurora
UrsaOS (Beta 2) → Niri + Dank Material Shell (historisch / Wartung)
```

Quellen der Plasma-Edition:

```text
packages/pkgbuilds/ursaos-desktop-plasma/
packages/pkgbuilds/ursaos-plasma-theme/
packages/pkgbuilds/ursaos-kara/
archiso/plasma/
```

`ursaos-desktop-plasma` ist die Desktopfamilie mit SDDM, Kitty, kuratierten
Apps, festem Look (**UrsaOS Aurora**) sowie **BearHub** und **BearWave** als
harten Abhängigkeiten. `scripts/build-iso.sh plasma` erzeugt die Plasma-
Live-ISO. Der Aufruf ohne Argument baut weiterhin die finale Beta-2-Niri-ISO
(Wartung).

Plasma und der SDDM-Anmeldebildschirm verwenden den paketierten UrsaOS-
Hintergrund / das Wallpaper-Paket `UrsaOS`. Neue Benutzer erhalten den Look
beim ersten Plasma-Login über die Apply-Skripte.

Wichtig: Der Advanced-Fallback `archinstall` installiert ein Arch-System aus
dem Internet. Er erzeugt keine vollständige UrsaOS-Plasma-Edition. Für eine
UrsaOS-Edition muss die Live-ISO die gewünschte Desktopumgebung bereits
enthalten und Calamares dieses getestete Live-System kopieren.

## 2. Was wir erreichen wollen

Die Plasma-ISO soll:

1. im Live-System direkt Plasma starten,
2. SDDM statt der Niri/DMS-greetd-Kette verwenden,
3. `ursaos-desktop-plasma` bereits im Live-System installiert haben,
4. Calamares als grafischen Installer anbieten,
5. nach der Installation ohne Live-Medium in Plasma booten,
6. die gemeinsame UrsaOS-Basis, das Branding und das Repository behalten.

Die Beta-2-Niri-ISO darf durch diesen Beta-3-Weg nicht verändert werden.

## 3. Profilstruktur

Das vorhandene Profil enthält viel gemeinsame Logik: UEFI-GRUB, Sprache,
Live-Benutzer, Netzwerk, Calamares, Branding und Bereinigung. Eine komplette
Kopie würde diese Dateien verdoppeln. Später würden Fehler in einem Profil
behoben und im anderen vergessen.

Darum gibt es ein dauerhaftes Plasma-Delta:

```text
archiso/profile/       gemeinsame Basis und Beta-2-Niri-ISO
archiso/plasma/        dauerhafte Beta-3-Plasma-Abweichungen
```

Das Build-Skript erstellt für einen Plasma-Build eine temporäre Kopie unter
`/var/tmp` und legt die Plasma-Abweichungen darüber. Das Quellprofil wird dabei
nicht dauerhaft verändert.

## 4. Welche Unterschiede braucht Plasma?

### 4.1 Paketliste

Die Niri-Live-Paketliste enthält unter anderem:

```text
ursaos-desktop-niri
ursaos-dms-shell
ursaos-dsearch
ursaos-dankcalendar
```

Für Plasma muss die im Delta definierte Paketliste stattdessen enthalten:

```text
ursaos-plasma-theme
ursaos-kara
ursaos-bearwave
ursaos-desktop-plasma
```

`ursaos-desktop-plasma` hängt fest an `ursaos-bearhub` und `ursaos-bearwave`
(Software-Hub und Internetradio der Standard-Plasma-Linie).

`ursaos-desktop-niri`, DMS, Niri-spezifische Dienste und Niri-spezifische
Live-Launcher dürfen nicht zusätzlich installiert werden. Sonst wäre die ISO
kein klarer Plasma-Desktop, sondern zwei Desktopstacks nebeneinander.

Gemeinsame Pakete bleiben erhalten, zum Beispiel:

```text
ursaos-base
ursaos-keyring
ursaos-installer
ursaos-update
ursaos-bearhub
```

### 4.2 Loginweg im Live-System

Die Niri-Ausgabe verwendet:

```text
greetd → ursaos-niri-session → niri → dms.service
```

Dieser Weg darf nicht einfach mit Plasma ergänzt werden. Für die Plasma-ISO
brauchen wir einen eigenen Live-Loginweg:

```text
SDDM → Plasma-Wayland → Plasma-Desktop
```

Die Live-ISO kann SDDM mit einem temporären Benutzer `ursa` automatisch
anmelden. Das ist nur für das flüchtige Live-System zulässig. Diese
Autologin-Konfiguration darf nicht in das installierte Ziel kopiert werden.

### 4.3 Installiertes Ziel

Calamares muss weiterhin den getesteten Live-Inhalt kopieren. Während der
Installation müssen deshalb:

- Live-Autologin und Live-Passwort entfernt werden,
- archiso-initramfs-Hooks entfernt werden,
- `ursaos-installer` selbst entfernt werden,
- SDDM für das installierte System aktiviert werden,
- der vom Benutzer angelegte Account als normaler Login verwendet werden.

Die vorhandenen Zielbereinigungen in `packages/pkgbuilds/ursaos-installer/`
bleiben die gemeinsame Grundlage. Plasma-spezifische Nacharbeit gehört in das
Plasma-Paket oder einen klar abgegrenzten Installer-Schritt, nicht in lose
Dateien innerhalb der VM.

## 5. Tatsächliche Quellstruktur

`archiso/plasma/` ist kein vollständig dupliziertes releng-Profil, sondern die
dauerhafte Quelle für die Plasma-Abweichungen. Das Skript kopiert das jeweils
ausgewählte Profil in ein temporäres Arbeitsverzeichnis und wendet dieses
eingecheckte Delta dort an. Die Plasma-spezifische Desktop- und SDDM-Quelle
bleibt im Paket:

```text
packages/pkgbuilds/ursaos-desktop-plasma/
archiso/plasma/packages.add
archiso/plasma/packages.remove
archiso/plasma/files.remove
archiso/plasma/airootfs/...           # dauerhafte Live-Abweichungen
scripts/build-iso.sh                 # Build-Komposition, kein Produktinhalt
```

Dadurch kann ein Plasma-Build die gemeinsame Live- und Calamares-Logik
verwenden, ohne das aktive Niri-Profil oder dessen Paketliste dauerhaft zu
verändern.

Beispiel für die gedachte Paket-Differenz:

```text
# packages.remove
ursaos-desktop-niri
ursaos-dms-shell
ursaos-dsearch
ursaos-dankcalendar
niri

# packages.add
ursaos-desktop-plasma
```

Das Build-Skript wendet diese Änderung in einer temporären Kopie des
Basisprofils sicher und reproduzierbar an. Das eingecheckte Niri-Profil wird
nicht mutiert.

## 6. Build-Skript

`scripts/build-iso.sh` baut ohne Argument weiterhin die Niri+DMS-Ausgabe. Für
Plasma gibt es den expliziten Aufruf:

```bash
sudo ./scripts/build-iso.sh plasma
```

Der implementierte Ablauf im Skript ist:

1. Argument prüfen: leer bedeutet Niri, `plasma` bedeutet Plasma.
2. Basisprofil nach einem lokalen temporären Verzeichnis kopieren.
3. Plasma-Delta anwenden.
4. Die benötigten Pakete im lokalen UrsaOS-Repository prüfen.
5. `ursaos-desktop-plasma` bauen oder als fehlend melden.
6. Die aus dem Delta erzeugte Paketliste und `packages.x86_64` validieren; SDDM ersetzt
   greetd nur im Plasma-Liveprofil.
7. Den gleichen GRUB-/Branding-/Calamares-Weg verwenden.
8. Mit `mkarchiso` bauen.
9. Den temporären Profilzustand immer per `trap` entfernen.

Der Standardaufruf ohne Argument erzeugt weiterhin den Beta-2-Niri-Build. Ein
Plasma-Build darf niemals stillschweigend die Standard-ISO ersetzen.

## 7. Lokaler Entwicklungsablauf

Alle Änderungen entstehen zuerst im Repository:

```bash
cd /home/sebastian/Projekte/development/current/linux
```

Zuerst das Plasma-Paket bauen:

```bash
./scripts/build-package.sh ursaos-desktop-plasma
```

Danach Syntax und Profil prüfen:

```bash
bash -n scripts/build-iso.sh
./scripts/validate-profile.sh
git diff --check
```

Dann wird die Plasma-VM mit dem tatsächlich gebauten Archiv aktualisiert.
Keine lose Datei nach `/usr` oder `/etc` kopieren. Versionen anpassen
(Beispielstand: `ursaos-desktop-plasma 0.1.0-22`):

```bash
scp -i ~/.ssh/id_ed25519_dns \
  packages/repo/ursaos-desktop-plasma-0.1.0-22-any.pkg.tar.zst \
  packages/repo/ursaos-bearwave-1.3.0-1-x86_64.pkg.tar.zst \
  packages/repo/ursaos-bearhub-0.10.8-1-any.pkg.tar.zst \
  root@192.168.122.11:/root/
```

In der VM (oder über das öffentliche Repo: `pacman -Syu`):

```bash
pacman -U /root/ursaos-desktop-plasma-0.1.0-22-any.pkg.tar.zst \
  /root/ursaos-bearwave-1.3.0-1-x86_64.pkg.tar.zst \
  /root/ursaos-bearhub-0.10.8-1-any.pkg.tar.zst
```

Danach werden die Anwendungen im laufenden Plasma getestet. Erst wenn der
Pakettest erfolgreich ist, wird die ISO gebaut.

## 8. Plasma-ISO bauen

```bash
./scripts/build-package.sh ursaos-desktop-plasma
sudo ./scripts/build-iso.sh plasma
```

Der Befehl erzeugt eine separate `ursaos-plasma-*.iso`. Für die aktive
Niri-Ausgabe bleibt `sudo ./scripts/build-iso.sh` der unveränderte Aufruf.

Der Build benötigt:

- `archiso` und `grub` auf dem Host,
- Root-Rechte für `mkarchiso`,
- ausreichend lokalen Speicher,
- kein NFS/CIFS als ISO-Arbeitsverzeichnis.

Der erwartete temporäre Arbeitsordner ist:

```text
/var/tmp/ursaos-iso-work
```

Nach einem abgebrochenen oder inkonsistenten Build kann dieser kontrolliert
entfernt werden:

```bash
sudo rm -rf /var/tmp/ursaos-iso-work
```

Danach wird die ISO erneut gebaut. Die erzeugte ISO und ihre SHA-256-Datei
liegen unter `out/`.

## 9. Testmatrix für die Plasma-ISO

Vor einer Veröffentlichung müssen mindestens diese Punkte geprüft werden:

1. UEFI-GRUB startet und zeigt das UrsaOS-Branding.
2. Live-Desktop ist Plasma, nicht Niri und nicht DMS.
3. SDDM-Greeter (Qt 6 / `kwin_wayland`) und Live-Anmeldung funktionieren.
4. Kitty startet als Standardterminal.
5. Firefox startet.
6. Dolphin, Kate, Ark, Spectacle, Gwenview und Okular starten.
7. Elisa, Filelight, KCalc und Discover starten.
8. **BearHub** und **BearWave** sind installiert und starten aus dem Menü.
9. Look **UrsaOS Aurora** (Farbschema, Dec, Icons, Kara im Panel) greift.
10. Tastaturlayout aus dem Installer bleibt nach dem Reboot in Plasma aktiv.
11. Netzwerk funktioniert.
12. Calamares startet aus dem Live-System.
13. Installation auf Btrfs funktioniert.
14. Neustart ohne ISO bootet das installierte Plasma-System.
15. Der installierte Account meldet sich über SDDM an (kein leerer Cursor).
16. Live-Autologin und Installer-Pakete sind nicht im installierten Ziel übrig.
17. Niri/DMS ist im Plasma-Ziel nicht versehentlich als zweiter Desktop aktiv.

Jeder Test wird mit Datum und Ergebnis in `Memory.md` eingetragen. Ein
erfolgreicher Pakettest ist noch kein erfolgreicher ISO- oder Clean-Install-
Test.

## 10. Was danach veröffentlicht wird

Eine Plasma-ISO braucht einen eigenen Namen und eine eigene Prüfsumme, zum
Beispiel:

```text
ursaos-plasma-YYYY.MM.DD-x86_64.iso
ursaos-plasma-YYYY.MM.DD-x86_64.iso.sha256
```

Sie darf nicht dieselbe Datei wie die Niri-ISO überschreiben. Release-Notes
müssen klar zwischen den Editionen unterscheiden. Plasma bleibt solange
Beta 3 darf erst veröffentlicht werden, wenn Live-Boot, Installation und
Reboot mehrfach getestet wurden.

## 11. Häufige Fehler

| Fehler | Ursache |
|---|---|
| Plasma-ISO startet Niri | Niri-Paket oder greetd-Session wurde aus der Basis übernommen |
| Schwarzer Live-Bildschirm | SDDM/Plasma-Live-Session ist nicht aktiviert |
| Installiertes System startet Live-Login | Live-SDDM-Autologin wurde nicht aus dem Ziel entfernt |
| Plasma-Apps fehlen | `ursaos-desktop-plasma` fehlt in der Plasma-Paketliste |
| Calamares fehlt | `ursaos-installer` wurde im Delta versehentlich entfernt |
| Niri und Plasma erscheinen beide | Desktop-Metapakete wurden nicht exklusiv behandelt |
| ISO-Build verändert dauerhaft ein Profil | Skript arbeitet direkt im Quellprofil statt in einer temporären Kopie |
| ISO-Build scheitert auf NFS | Archiso-Arbeitsverzeichnis liegt nicht auf lokalem Speicher |

## 12. Definition of done

Der Plasma-ISO-Weg ist für eine **öffentliche** Plasma-Beta fertig, wenn:

- das Delta-Profil reproduzierbar angewendet wird,
- `build-iso.sh plasma` die Standard-Plasma-Edition baut,
- `build-iso.sh` ohne Argument die finale Niri-ISO nur noch als Wartungspfad baut,
- beide Profile die gemeinsame Branding- und Calamares-Logik verwenden,
- BearHub/BearWave und der Plasma-Look im Live- und Zielsystem vorhanden sind,
- Paket-, Live-, Installations- und Reboot-Test dokumentiert sind,
- `repo.ursaos.dev` die signierten Plasma- und Bear-Pakete führt,
- `Memory.md` und die öffentlichen Dokumente den tatsächlichen Stand nennen.
