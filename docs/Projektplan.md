# Projektplan – MusicHub (Arbeitstitel)

| | |
|---|---|
| Version | 0.3 (Stack: Flutter/Dart) |
| Datum | 21.11.2026 |
| Arbeitsweise | Privatprojekt, iterativ. Jeder Meilenstein endet mit etwas, das man benutzen kann. |

Aufwand: **S** ≈ 1–2 Abende, **M** ≈ 1 Wochenende, **L** ≈ 2–3 Wochenenden (mit Claude als Pair-Programmer). Dart-Einarbeitung ist in M1 eingerechnet.

---

## Sofort erledigen (heute, 5 Minuten)

- [ ] **Spotify „Erweiterte Streaming-Historie“ anfordern** (spotify.com → Konto → Datenschutzeinstellungen → Daten herunterladen). Dauert bis zu 30 Tage.

## Phase 1 – Sync-Hub auf Windows & Linux

### M0 · Vorbereitung (S)
- [x] Flutter SDK 3.50.1 + VS 2022 Build Tools installiert, `flutter doctor` für Windows grün
- [ ] Windows-Entwicklermodus einschalten (nötig für Plugins/Windows-Build)
- [ ] Spotify- und Tidal-Entwickler-App anlegen. Dabei Screenshots für den späteren Einrichtungsassistenten machen.
- [x] Aktuelle API-Bedingungen prüfen. **Ergebnis: Go.** Spotify mit Einschränkungen (Premium für Besitzer, 5 Nutzer, keine Batch-Abfragen, nur eigene Playlists), Details in Pflichtenheft Kap. 3.2. Tidal: PKCE bestätigt, Endpunkte werden in M3 geprüft.
- [ ] Klären: Hast du (noch) Spotify Premium? Ohne Premium läuft der Spotify-Import über den Datenexport „Kontodaten“, zusätzlich zur Streaming-Historie anfordern.
- [ ] **Privates** Git-Repo anlegen, Dokumente ablegen
- **Ergebnis:** Entwicklungsumgebung läuft, Client-IDs vorhanden, offene Punkte geklärt.

### M1 · Grundgerüst (M)
- [x] Flutter-Projekt (Windows, Linux, Android vorbereitet), `flutter_lints`
- [x] SQLite + Migrationssystem, Schema v1 inkl. UUIDv7, Tombstones, `change_log`, HLC, FTS5 (18 Tests)
- [x] Job-Queue mit Fortschritt, Abbruch, Checkpoints und Wiederaufnahme nach Neustart (8 Tests)
- [x] App-Shell: responsive Navigation (Seitenleiste / Menü), Dark Mode, Einstellungen (3 Widget-Tests)
- [ ] Deutsche Texte über `l10n` auslagern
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
- [ ] Offen (→ M5): Komplette Liste bei 50k Songs braucht ~300 ms (Ziel < 200 ms), Suche 24 ms. Lösung z. B. vorberechnete Anzeige-Spalten oder Laden in Seiten.
- **Ergebnis:** Deine komplette Spotify-Bibliothek ist in der App. ✅ Abnahme 1

### M3 · Tidal-Import (M)
- [x] API anhand der offiziellen OpenAPI-Spezifikation geprüft (Endpunkte, Scopes, Limits)
- [x] Tidal-Adapter Lesen (JSON:API): Favoriten-Songs/-Alben/-Künstler, eigene + gespeicherte Playlists, Details in Paketen à 20, nur unbekannte Songs nachladen
- [x] Gleiche ISRC wie bei Spotify → ein Song mit beiden Diensten, Herkunfts-Icons
- [x] Einstellungen für Spotify und Tidal vereinheitlicht (eine Verbindungsklasse, eine Ansicht)
- [ ] Test mit echtem Tidal-Konto (Client-ID, Redirect-URI im Portal)
- **Ergebnis:** Spotify + Tidal zusammen in einer Bibliothek.

### M4 · Matching-Engine (L) – Herzstück
- [ ] Normalisierung, Jaro-Winkler, Score-Funktion mit Unit-Tests
- [ ] Testdatensatz aus echter Bibliothek (≥ 200 Fälle)
- [ ] ISRC- und Fuzzy-Suche im Zieldienst, SQL-Vorfilter
- [ ] Prüfliste-UI
- **Ergebnis:** ≥ 95 % automatisch korrekt zugeordnet. ✅ Abnahme 3

### M5 · Kuratierung (L)
- [ ] Eigene Playlists: anlegen, bearbeiten, Drag & Drop (Fractional Index), Ordner
- [ ] Tags, Duplikat-Finder, Zusammenführen/Aufteilen, Undo
- **Ergebnis:** Du kannst deine Musik in der App komplett neu sortieren.

### M6 · Sync zu Diensten (L)
- [ ] Schreibfunktionen der Adapter (Tidal zuerst, dann Spotify)
- [ ] Sync-Ziele, Drei-Wege-Diff, Vorschau-Dialog, Batches, Wiederaufnahme, Protokoll, Auto-Backup
- [ ] Likes/Favoriten übertragen (nur hinzufügen), „In Tidal/Spotify öffnen“
- **Ergebnis:** Playlist in der App → Klick → aktuell in Tidal. ✅ Abnahme 2
- 🎯 **MVP erreicht, das Kernziel ist erfüllt.**

### M7 · Historie & Statistiken (L)
- [ ] Spotify: ZIP-Parser der erweiterten Streaming-Historie im Isolate → `play_event`, fehlende Tracks per API nachladen. Quelle: die Original-JSON-Dateien, die damals zu stats.fm hochgeladen wurden, oder neu bei Spotify anfordern.
- [ ] **Last.fm (Tidal-Historie):** API-Key-Einrichtung, Import über `user.getRecentTracks` (seitenweise, inkrementell, Checkpoints), Dauer über `track.getInfo`, Test mit echtem Konto inkl. versteckter Historie
- [ ] Doppelte Wiedergaben aus Spotify + Last.fm erkennen (Zeitfenster-Regel, Pflichtenheft Kap. 3.3a)
- [ ] Statistik-Seite (Top-Listen, Hörzeit-Diagramm mit `CustomPaint`), „Als Playlist speichern“, Hinweis „Daten von Last.fm“
- Kann vorgezogen werden: Der Last.fm-Import hängt nur von M1/M2 ab. Die Verknüpfung mit Bibliotheks-Songs wird aber erst mit M4 (Matching) gut.
- **Ergebnis:** ✅ Abnahme 4

### M8 · Freunde-&-Familie-tauglich (M)
- [ ] Einrichtungsassistent mit Anleitung + Screenshots, Verbindungstest, verständliche Fehlermeldungen
- [ ] Windows-Installer (Inno Setup), Linux-AppImage
- [ ] Passwortgeschützter Download-Bereich auf dem vServer, Update-Hinweis über `latest.json`, „Fehlerbericht exportieren“
- [ ] Linux ohne Schlüsselspeicher: Passwort-Fallback für Tokens
- [ ] Test mit einer nicht-technischen Person
- **Ergebnis:** ✅ Abnahme 5, die App kann weitergegeben werden.

## Phase 2 – Eigener Player

### M9 · Player-Prototyp (S) – Risiko klären
- [ ] `media_kit`: ein Song von YouTube auf Windows **und** Linux abspielen, einmal über **yt-dlp**, einmal über **youtube_explode_dart**
- [ ] Klären, ob yt-dlp eine JavaScript-Laufzeit (Deno) braucht. Download + Prüfsumme + Selbst-Update testen.
- [ ] Pakete für OS-Mediensteuerung testen (SMTC, MPRIS)
- Kann jederzeit nach M1 vorgezogen werden, wenn du den Player früher willst. Er ist unabhängig vom Sync-Teil.
- **Ergebnis:** Technik bestätigt oder Plan angepasst.

### M10 · Player (L)
- [ ] Player-Kern: Warteschlange, Shuffle, Repeat, Vorladen, Player-Leiste
- [ ] `AudioSource`-Schnittstelle, YouTube-Quelle als Modul (nur `main_full.dart`, standardmäßig aus) mit zwei Resolvern und automatischem Fallback
- [ ] Track → Video-Zuordnung mit Speicherung und manueller Korrektur
- [ ] Medientasten, Wiedergaben → `play_event`
- **Ergebnis:** ✅ Abnahme 6
- (K) Lokale Dateien als Quelle, Tidal-SDK prüfen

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
M0 → M1 → M2 → M3 → M4 → M5 → M6 (MVP) → M7 → M8 ─┬─► M9 → M10        (Phase 2)
                                ↑                  └─► M11 → M12       (Phase 3)
  Spotify-Datenexport ──────────┘ (bis M7)
```

- M5 und M7 sind tauschbar, falls der Datenexport früher da ist.
- M8 kann nach hinten rücken, solange nur du die App nutzt.
- Phase 2 und 3 sind unabhängig voneinander. M11 vor M10 geht auch.

## Größte Risiken

| Risiko | Gegenmaßnahme |
|---|---|
| Spotify verschärft API-Zugang weiter | Früh prüfen (M0). Datenexport als Fallback. Spotify ist für dich vor allem Quelle. |
| Eigene API-Zugänge zu schwierig für Laien | Einrichtungsassistent (M8), Test mit echter Person. |
| Tidal-API unvollständig | Fehlende Funktionen dokumentieren, ggf. inoffizielle Endpunkte als Notlösung. |
| Matching ungenau bei Klassik/Remasters/Live | Prüfliste, manuelle Entscheidungen bleiben dauerhaft gespeichert. |
| YouTube-Quelle bricht durch YouTube-Änderungen | Zwei Resolver mit Fallback, yt-dlp aktualisiert sich selbst, Modul isoliert, Player springt bei Fehlern weiter. |
| Spotify-Dev-Mode (Premium-Pflicht, 5 Nutzer) | Bestätigt. Gemeinsame App für bis zu 5 Personen oder eigene App. Sonst Import über Datenexport. |
| Dart ist neu für dich | Kleine Schritte in M1. Logik in `core/` ist reines Dart und Python sehr ähnlich. |
| Projekt wird zu groß | Nach M6 ist ein vollständig nutzbares Produkt da. Alles danach ist optional. |
