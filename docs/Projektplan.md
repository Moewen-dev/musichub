# Projektplan – MusicHub (Arbeitstitel)

| | |
|---|---|
| Version | 0.4 (Stack: Flutter/Dart, ohne eigenen Player) |
| Datum | 26.11.2026 |
| Arbeitsweise | Privatprojekt, iterativ. Jeder Meilenstein endet mit etwas, das man benutzen kann. |

Aufwand: **S** ≈ 1–2 Abende, **M** ≈ 1 Wochenende, **L** ≈ 2–3 Wochenenden (mit Claude als Pair-Programmer). Dart-Einarbeitung ist in M1 eingerechnet.

---

## Sofort erledigen (heute, 5 Minuten)

- [ ] **Spotify „Erweiterte Streaming-Historie“ anfordern** (spotify.com → Konto → Datenschutzeinstellungen → Daten herunterladen). Dauert bis zu 30 Tage.

## Phase 1 – Sync-Hub auf Windows & Linux

### M0 · Vorbereitung (S)
- [x] Flutter SDK 3.50.1 + VS 2022 Build Tools installiert, `flutter doctor` für Windows grün
- [x] Windows-Entwicklermodus einschalten (nötig für Plugins/Windows-Build)
- [ ] Spotify- und Tidal-Entwickler-App anlegen. Dabei Screenshots für den späteren Einrichtungsassistenten machen.
- [x] Aktuelle API-Bedingungen prüfen. **Ergebnis: Go.** Spotify mit Einschränkungen (Premium für Besitzer, 5 Nutzer, keine Batch-Abfragen, nur eigene Playlists), Details in Pflichtenheft Kap. 3.2. Tidal: PKCE bestätigt, Endpunkte werden in M3 geprüft.
- [ ] Klären: Hast du (noch) Spotify Premium? Ohne Premium läuft der Spotify-Import über den Datenexport „Kontodaten“, zusätzlich zur Streaming-Historie anfordern.
- [x] **Privates** Git-Repo anlegen, Dokumente ablegen
- **Ergebnis:** Entwicklungsumgebung läuft, Client-IDs vorhanden, offene Punkte geklärt.

### M1 · Grundgerüst (M)
- [x] Flutter-Projekt (Windows, Linux, Android vorbereitet), `flutter_lints`
- [x] SQLite + Migrationssystem, Schema v1 inkl. UUIDv7, Tombstones, `change_log`, HLC, FTS5 (18 Tests)
- [x] Job-Queue mit Fortschritt, Abbruch, Checkpoints und Wiederaufnahme nach Neustart (8 Tests)
- [x] App-Shell: responsive Navigation (Seitenleiste / Menü), Dark Mode, Einstellungen (3 Widget-Tests)
- [x] Texte über `l10n` ausgelagert (`lib/l10n/app_de.arb`, Vorlage) und Englisch ergänzt (`app_en.arb`); Sprache in den Einstellungen wählbar (System / Deutsch / English), Zahlen und Daten im Format der Sprache
- [ ] Englische Texte gegenlesen
- [x] Secure Storage (OS-Schlüsselspeicher), Logging mit Rotation und Token-Maskierung, Backup per `VACUUM INTO` inkl. Knopf in den Einstellungen
- [x] HTTP-Hilfsschicht (Retry, 429/Retry-After, 5xx-Backoff, Token-Refresh bei 401) + OAuth-PKCE mit Loopback-Server und Token-Manager (24 Tests)
- [x] Windows-Build läuft, App startet, Log und Datenbank werden angelegt
- **Ergebnis:** Startbare App mit Navigation auf Windows und Linux.

### M2 · Spotify-Import (M)
- [x] Spotify-Adapter (Endpunkte Stand 02/2026): Playlists, Items, Liked Songs, Alben, Künstler
- [x] Import-Job → `service_track` + kanonische `track`-Einträge (ISRC), Snapshot-Abgleich, zurückgenommene Likes, Wiederaufnahme
- [x] Import aus Datenexport „Kontodaten“ (ZIP, ohne API/Premium)
- [x] Bibliotheksansicht (virtualisierte Liste, FTS5-Suche, Sortierung), Playlist-Liste + Detail, Fortschrittsanzeige
- [ ] Test mit echtem Spotify-Konto (braucht Client-ID bzw. Datenexport)
- [x] ~~Offen (→ M5)~~ Liste bei 50k Songs: erst sortierte IDs, Details seitenweise → 27–90 ms je nach Sortierung (vorher ~330 ms), Suche 14 ms
- **Ergebnis:** Deine komplette Spotify-Bibliothek ist in der App. ✅ Abnahme 1

### M3 · Tidal-Import (M)
- [x] API anhand der offiziellen OpenAPI-Spezifikation geprüft (Endpunkte, Scopes, Limits)
- [x] Tidal-Adapter Lesen (JSON:API): Favoriten-Songs/-Alben/-Künstler, eigene + gespeicherte Playlists, Details in Paketen à 20, nur unbekannte Songs nachladen
- [x] Gleiche ISRC wie bei Spotify → ein Song mit beiden Diensten, Herkunfts-Icons
- [x] Einstellungen für Spotify und Tidal vereinheitlicht (eine Verbindungsklasse, eine Ansicht)
- [x] Test mit echtem Tidal-Konto (Client-ID, Redirect-URI im Portal)
- **Ergebnis:** Spotify + Tidal zusammen in einer Bibliothek.

### M4 · Matching-Engine (L) – Herzstück
- [x] Normalisierung, Jaro-Winkler, Score-Funktion mit Unit-Tests (28 Tests, davon 20 typische Fälle als Startdatensatz)
- [ ] Testdatensatz aus echter Bibliothek (≥ 200 Fälle) – braucht deine importierte Bibliothek
- [x] Lokaler Abgleich (Index nach Künstler/ISRC), ISRC- und Freitextsuche in Spotify und Tidal, Abgleich als Hintergrund-Job mit Wiederaufnahme
- [x] Prüfliste-UI: Abgleich starten (mit Dienst / nur lokal / erneut suchen), Kandidaten mit Konfidenz, Übernehmen, „Gibt es dort nicht“, Anhören in Spotify/Tidal
- [ ] Test mit echten Konten (Suchqualität, Rate-Limits bei großer Bibliothek)
- **Ergebnis:** ≥ 95 % automatisch korrekt zugeordnet. ✅ Abnahme 3

### M5 · Kuratierung (L)
- [x] Eigene Playlists: anlegen, umbenennen, löschen, Songs hinzufügen/entfernen, Drag & Drop (Fractional Index, nur ein Eintrag ändert sich)
- [x] Importierte Playlists schreibgeschützt (werden beim Import überschrieben), „Als eigene Playlist kopieren“
- [x] Song-Menü in Bibliothek und Playlists: zu Playlist hinzufügen, in Spotify/Tidal anhören
- [x] Ordner für Playlists (rein lokal, auch für importierte; Löschen lässt die Playlists stehen)
- [x] Mehrfachauswahl in der Bibliothek (Kontrollkästchen, Shift+Klick für Bereiche, „Alle auswählen“)
- [x] Duplikat-Finder (Zuordnungen aus dem Abgleich + gleicher Score ≥ 0,90 je Hauptkünstler), „Keine Duplikate“ dauerhaft (Schema v4)
- [x] Zusammenführen: Dienste, Playlists, Likes, Abgleich-Ergebnisse, Wiedergaben wandern zum bleibenden Song
- [x] Rückgängig für alle Bearbeitungen (letzte 50 Schritte, Snackbar „Rückgängig“, Strg+Z), umgesetzt als normale Änderungen (Geräte-Sync-tauglich)
- [x] Tags: anlegen, an einzelne oder ausgewählte Songs vergeben, als Etikett anzeigen, filtern, umbenennen, löschen (Schema v5)
- [x] Aufteilen: eine Dienst-Fassung wird wieder eigener Song (Song-Menü → „Aufteilen …“), Likes und importierte Playlists dieses Dienstes wandern mit
- [x] Duplikat-Suche im Hintergrund-Isolate, Oberfläche bleibt flüssig
- **Ergebnis:** Du kannst deine Musik in der App komplett neu sortieren. ✅ M5 abgeschlossen

### M6 · Sync zu Diensten (L)
- [x] Schreibfunktionen Tidal (Playlist anlegen, Einträge hinzufügen/entfernen/verschieben, Favoriten)
- [ ] Schreibfunktionen Spotify (wartet auf Premium)
- [x] Sync-Ziele, Drei-Wege-Diff, Vorschau-Dialog, Batches, Wiederaufnahme, Protokoll, Auto-Backup
- [x] Likes/Favoriten übertragen (nur hinzufügen), „In Tidal/Spotify öffnen“
- [x] Praxistest mit echtem Tidal-Konto
- **Ergebnis:** Playlist in der App → Klick → aktuell in Tidal. ✅ Abnahme 2
- 🎯 **MVP erreicht, das Kernziel ist erfüllt.**

### M7 · Historie & Statistiken (L)
- [x] Spotify: Parser der Streaming-Historie im Isolate → `play_event` (ZIP oder lose JSON; `Streaming_History_Audio_*`, alte `endsong_*` wie bei stats.fm, Kontodaten `StreamingHistory*`), Zuordnung über Spotify-ID, Abgleich oder Künstler + Titel (Schema v6)
- [ ] Spotify: fehlende Tracks per API nachladen (nur bei Bedarf, wartet auf Premium)
- [ ] Praxistest mit echten Spotify-Historie-Dateien
- [x] **Last.fm (Tidal-Historie):** API-Key-Einrichtung, Import über `user.getRecentTracks` (seitenweise, inkrementell, Checkpoints), Dauer über `track.getInfo`, Erkennung versteckter Historie (Fehler 17), „Last.fm-Daten löschen“
- [x] Last.fm: Test mit echtem Konto
- [x] Doppelte Wiedergaben aus Spotify + Last.fm erkennen (Zeitfenster-Regel, Pflichtenheft Kap. 3.3a), ebenso Kontodaten- neben erweiterter Historie; Option „Last.fm nur für Tage ohne Spotify-Daten“
- [x] Statistik-Seite (Zeitraum/Jahr, Kennzahlen, Top-Songs/-Künstler/-Alben, Hörzeit-Diagramm mit `CustomPaint` und Hover), „Als Playlist speichern“, Hinweis „Daten von Last.fm“, Mindestdauer einstellbar (10/30/60 s)
- Kann vorgezogen werden: Der Last.fm-Import hängt nur von M1/M2 ab. Die Verknüpfung mit Bibliotheks-Songs wird aber erst mit M4 (Matching) gut.
- **Ergebnis:** ✅ Abnahme 4

### M8 · Freunde-&-Familie-tauglich (M)
- [x] Einrichtungsassistent beim Erststart (Dienste wählen, Schritt-für-Schritt-Anleitung je Dienst, Redirect-URI zum Kopieren, „Verbinden und testen“ mit Abbrechen, erster Import), jederzeit aus den Einstellungen erreichbar
- [x] Verständliche Fehlermeldungen (Anmeldung, HTTP-Fehler, Netz, Port belegt) in Assistent, Einstellungen und Job-Leiste
- [ ] Screenshots für den Assistenten (`assets/setup/`, Platz ist vorbereitet)
- [x] Build-Skripte: Windows-Installer (Inno Setup, ohne Adminrechte) + ZIP, Linux-AppImage + tar.gz
- [x] AppImage + tar.gz gebaut und getestet (PikaOS, Flutter 3.50.1): startet, legt Datenbank und Log an
- [ ] Windows-Installer auf einem echten Windows testen (gebaut wird er seit v0.1.0 in der Pipeline)
- [x] Update-Hinweis über `latest.json` („Später“ je Version), „Fehlerbericht exportieren“ (ohne Namen, Tokens, Pfade)
- [x] ~~Download-Bereich auf dem vServer~~ → Verteilung über öffentliche GitHub-Releases: Pipeline hängt `latest.json` an jedes Release, Release-Builds fragen `releases/latest/download/latest.json` ab
- [x] Erstes Release v0.1.0 über die Pipeline (APK, AppImage, tar.gz, Setup.exe, ZIP, `latest.json`); Build mit Version 0.0.9 erkennt das Update
- [x] Linux ohne Schlüsselspeicher: Passwort-Fallback (AES-256-GCM, PBKDF2), Entsperren beim Start, „Passwort vergessen“, „nur für diese Sitzung“
- [x] Linux ohne Keyring: App stürzte ab (`LibsecretError` → `std::terminate`), weil die Flutter-Engine eigene `_Unwind_*`-Symbole exportiert. Behoben in `linux/runner/CMakeLists.txt` (libgcc_s zuerst laden); jetzt greift der Fallback, mit Keyring unverändert
- [ ] Passwort-Fallback ohne Keyring einmal von Hand durchklicken (einrichten, Neustart + Entsperren, „Passwort vergessen“, „nur für diese Sitzung“)
- [ ] Test mit einer nicht-technischen Person
- **Ergebnis:** ✅ Abnahme 5, die App kann weitergegeben werden.

## ~~Phase 2 – Eigener Player~~ (gestrichen)

Statt eigenem Player öffnet die App Songs zum Anhören in Spotify bzw. Tidal (Pflichtenheft Kap. 7). Der Knopf ist in der Prüfliste schon da (M4), Bibliothek und Playlists folgen in M5.

## Phase 3 – Android & Geräte-Sync

### M11 · Android (L)
- [ ] Mobile Layouts feinschliffen, OAuth mit App-Link (`musichub://callback`)
- [ ] Hintergrundwiedergabe + Sperrbildschirm-Steuerung
- [ ] Performance-Test mit großer Bibliothek auf Mittelklasse-Handy, signierte APK

### M12 · Sync-Server (L, optional)
- [ ] Dart-Server + SQLite in Docker auf dem vServer, HTTPS über Reverse Proxy
- [ ] Konten (Admin legt an), `POST/GET /changes`
- [ ] Client: Push/Pull des `change_log`, E2E-Verschlüsselung, Konfliktauflösung (HLC, LWW)
- [ ] Test: Änderungen auf PC und Handy gleichzeitig, danach beide identisch

## Reihenfolge & Abhängigkeiten

```
M0 → M1 → M2 → M3 → M4 → M5 → M6 (MVP) → M7 → M8 ───► M11 → M12       (Phase 3)
                                ↑                  └─► M11 → M12       (Phase 3)
  Spotify-Datenexport ──────────┘ (bis M7)
```

- M5 und M7 sind tauschbar, falls der Datenexport früher da ist.
- M8 kann nach hinten rücken, solange nur du die App nutzt.
- Phase 2 (eigener Player, M9/M10) ist gestrichen. Die Nummern M11/M12 bleiben, damit Verweise stimmen.

## Größte Risiken

| Risiko | Gegenmaßnahme |
|---|---|
| Spotify verschärft API-Zugang weiter | Früh prüfen (M0). Datenexport als Fallback. Spotify ist für dich vor allem Quelle. |
| Eigene API-Zugänge zu schwierig für Laien | Einrichtungsassistent (M8), Test mit echter Person. |
| Tidal-API unvollständig | Fehlende Funktionen dokumentieren, ggf. inoffizielle Endpunkte als Notlösung. |
| Matching ungenau bei Klassik/Remasters/Live | Prüfliste, manuelle Entscheidungen bleiben dauerhaft gespeichert. |
| Spotify-Dev-Mode (Premium-Pflicht, 5 Nutzer) | Bestätigt. Gemeinsame App für bis zu 5 Personen oder eigene App. Sonst Import über Datenexport. |
| Dart ist neu für dich | Kleine Schritte in M1. Logik in `core/` ist reines Dart und Python sehr ähnlich. |
| Projekt wird zu groß | Nach M6 ist ein vollständig nutzbares Produkt da. Alles danach ist optional. |
