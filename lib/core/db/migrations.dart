/// Datenbank-Migrationen. Index 0 = Version 1, Index 1 = Version 2 usw.
///
/// Regeln:
/// - Bestehende Einträge NIE ändern, nur neue anhängen.
/// - Jede Migration läuft in einer eigenen Transaktion.
///
/// Konventionen für synchronisierbare Tabellen (Phase 3, Geräte-Sync):
/// - `id` TEXT = UUIDv7
/// - `created_at` / `updated_at` INTEGER = ms seit Epoch
/// - `deleted_at` INTEGER NULL = Soft-Delete (Tombstone), nie echt löschen
/// - `hlc` TEXT = Hybrid Logical Clock der letzten Änderung
const List<String> migrations = [
  _v1Initial,
  _v2ServiceMapping,
  _v3Matching,
  _v4Duplicates,
  _v5Tags,
  _v6History,
];

/// v6 (M7): Hörhistorie aus Spotify und Last.fm.
///
/// - `song_key`: normalisierter „Künstler | Titel“, für Zuordnung, doppelte
///   Wiedergaben und Statistiken über nicht zugeordnete Songs.
/// - `duplicate_of`: Last.fm-Scrobble, der dieselbe Wiedergabe wie ein
///   Spotify-Eintrag ist (zählt nicht mit).
/// - Eindeutig je Quelle + Zeit + Song: erneuter Import erzeugt nichts doppelt.
/// - `lastfm_track_info`: Songdauer laut Last.fm (nur lokal, neu ladbar).
const _v6History = '''
ALTER TABLE play_event ADD COLUMN song_key TEXT;
ALTER TABLE play_event ADD COLUMN duplicate_of TEXT;
CREATE UNIQUE INDEX idx_play_event_unique
  ON play_event(source, ts, coalesce(service_track_uri, ''), coalesce(song_key, ''))
  WHERE deleted_at IS NULL;
CREATE INDEX idx_play_event_source_ts ON play_event(source, ts);
CREATE INDEX idx_play_event_song ON play_event(song_key);

CREATE TABLE lastfm_track_info (
  song_key    TEXT PRIMARY KEY,
  duration_ms INTEGER,
  fetched_at  INTEGER NOT NULL
) STRICT;
''';

/// v5 (M5): Indizes für Tags.
const _v5Tags = '''
CREATE INDEX idx_track_tag_tag ON track_tag(tag_id, track_id);
CREATE INDEX idx_track_tag_track ON track_tag(track_id);
''';

/// v4 (M5): vom Nutzer als „keine Duplikate“ markierte Song-Paare.
/// `track_a` < `track_b`, damit jedes Paar nur einmal vorkommt.
const _v4Duplicates = '''
CREATE TABLE duplicate_dismissed (
  id      TEXT PRIMARY KEY,
  track_a TEXT NOT NULL REFERENCES track(id),
  track_b TEXT NOT NULL REFERENCES track(id),
$_syncColumns
) STRICT;
CREATE UNIQUE INDEX idx_duplicate_dismissed ON duplicate_dismissed(track_a, track_b);
CREATE INDEX idx_playlist_item_track ON playlist_item(track_id);
CREATE INDEX idx_library_item_entity ON library_item(entity_id);
''';

/// v3 (M4): Songs, die es in einem Dienst nicht gibt.
///
/// - `not_found`: Suche ergab nichts Passendes (wird bei „erneut suchen“
///   wiederholt).
/// - `confirmed_missing`: vom Nutzer bestätigt („gibt es nicht“), wird nie
///   automatisch überschrieben.
const _v3Matching = '''
CREATE TABLE match_miss (
  id       TEXT PRIMARY KEY,
  track_id TEXT NOT NULL REFERENCES track(id),
  service  TEXT NOT NULL,
  reason   TEXT NOT NULL CHECK (reason IN ('not_found', 'confirmed_missing')),
$_syncColumns
) STRICT;
CREATE UNIQUE INDEX idx_match_miss_unique ON match_miss(track_id, service);
-- Fassung (Tidal liefert „Live“, „Remastered“ … getrennt vom Titel).
ALTER TABLE service_track ADD COLUMN version TEXT;
CREATE INDEX idx_match_service ON match(service, status);
CREATE INDEX idx_service_track_service ON service_track(service, track_id);
''';

/// v2 (M2): Zuordnung Dienst-ID → eigene ID für Künstler/Alben, Herkunfts-
/// infos für importierte Playlists.
const _v2ServiceMapping = '''
CREATE TABLE service_entity (
  service     TEXT NOT NULL,
  entity_type TEXT NOT NULL CHECK (entity_type IN ('artist', 'album')),
  service_id  TEXT NOT NULL,
  entity_id   TEXT NOT NULL,
  PRIMARY KEY (service, entity_type, service_id)
) STRICT;

-- Snapshot-Kennung des Dienstes: unverändert → Inhalte nicht neu laden.
ALTER TABLE playlist ADD COLUMN origin_snapshot TEXT;
-- Besitzer laut Dienst (Anzeigename).
ALTER TABLE playlist ADD COLUMN origin_owner TEXT;
-- 0 = Inhalte per API nicht lesbar (fremde Playlist, Spotify-Einschränkung).
ALTER TABLE playlist ADD COLUMN origin_readable INTEGER NOT NULL DEFAULT 1;

CREATE UNIQUE INDEX idx_playlist_origin ON playlist(origin_service, origin_id)
  WHERE origin_id IS NOT NULL;
CREATE INDEX idx_artist_name ON artist(name COLLATE NOCASE);
CREATE INDEX idx_library_item_service ON library_item(service, entity_type);
''';

const _syncColumns = '''
  created_at  INTEGER NOT NULL,
  updated_at  INTEGER NOT NULL,
  deleted_at  INTEGER,
  hlc         TEXT    NOT NULL''';

const _v1Initial = '''
-- Schlüssel/Wert-Speicher für App-Metadaten (z. B. eigene Geräte-ID).
CREATE TABLE meta (
  key   TEXT PRIMARY KEY,
  value TEXT NOT NULL
) STRICT;

CREATE TABLE device (
  id         TEXT PRIMARY KEY,
  name       TEXT NOT NULL,
  created_at INTEGER NOT NULL
) STRICT;

-- ── Kanonische Musikdaten ────────────────────────────────────────────────
CREATE TABLE artist (
  id          TEXT PRIMARY KEY,
  name        TEXT NOT NULL,
  sort_name   TEXT,
$_syncColumns
) STRICT;

CREATE TABLE album (
  id           TEXT PRIMARY KEY,
  title        TEXT NOT NULL,
  release_date TEXT,
  upc          TEXT,
  artwork_url  TEXT,
$_syncColumns
) STRICT;

CREATE TABLE track (
  id          TEXT PRIMARY KEY,
  title       TEXT NOT NULL,
  version     TEXT,
  duration_ms INTEGER,
  isrc        TEXT,
  album_id    TEXT REFERENCES album(id),
  explicit    INTEGER NOT NULL DEFAULT 0,
$_syncColumns
) STRICT;
CREATE INDEX idx_track_isrc  ON track(isrc);
CREATE INDEX idx_track_album ON track(album_id);

CREATE TABLE track_artist (
  track_id  TEXT NOT NULL REFERENCES track(id),
  artist_id TEXT NOT NULL REFERENCES artist(id),
  position  INTEGER NOT NULL,
  PRIMARY KEY (track_id, artist_id)
) STRICT;
CREATE INDEX idx_track_artist_artist ON track_artist(artist_id);

-- Volltextsuche. Wird von der Repository-Schicht gepflegt.
CREATE VIRTUAL TABLE track_fts USING fts5(
  track_id UNINDEXED,
  title,
  artists,
  album,
  tokenize = 'unicode61 remove_diacritics 2'
);

-- ── Dienst-Rohdaten (nur lokal, nicht synchronisiert) ─────────────────────
CREATE TABLE service_track (
  service          TEXT NOT NULL,
  service_track_id TEXT NOT NULL,
  track_id         TEXT REFERENCES track(id),
  isrc             TEXT,
  title            TEXT NOT NULL,
  artists          TEXT NOT NULL,
  album            TEXT,
  duration_ms      INTEGER,
  available        INTEGER NOT NULL DEFAULT 1,
  raw_json         TEXT,
  fetched_at       INTEGER NOT NULL,
  PRIMARY KEY (service, service_track_id)
) STRICT;
CREATE INDEX idx_service_track_track ON service_track(track_id);
CREATE INDEX idx_service_track_isrc  ON service_track(isrc);

-- Zuordnung kanonischer Track ↔ Dienst-Track (synchronisiert).
CREATE TABLE match (
  id               TEXT PRIMARY KEY,
  track_id         TEXT NOT NULL REFERENCES track(id),
  service          TEXT NOT NULL,
  service_track_id TEXT NOT NULL,
  method           TEXT NOT NULL CHECK (method IN ('isrc', 'fuzzy', 'manual')),
  confidence       REAL NOT NULL,
  status           TEXT NOT NULL CHECK (status IN ('auto', 'review', 'confirmed', 'rejected')),
$_syncColumns
) STRICT;
CREATE UNIQUE INDEX idx_match_unique ON match(track_id, service, service_track_id);

-- ── Playlists & Organisation ──────────────────────────────────────────────
CREATE TABLE folder (
  id        TEXT PRIMARY KEY,
  name      TEXT NOT NULL,
  parent_id TEXT REFERENCES folder(id),
$_syncColumns
) STRICT;

CREATE TABLE playlist (
  id              TEXT PRIMARY KEY,
  name            TEXT NOT NULL,
  description     TEXT,
  folder_id       TEXT REFERENCES folder(id),
  is_smart        INTEGER NOT NULL DEFAULT 0,
  smart_rule_json TEXT,
  origin_service  TEXT,
  origin_id       TEXT,
$_syncColumns
) STRICT;

-- sort_key = Fractional Index: Umsortieren ändert nur einen Eintrag.
CREATE TABLE playlist_item (
  id          TEXT PRIMARY KEY,
  playlist_id TEXT NOT NULL REFERENCES playlist(id),
  track_id    TEXT NOT NULL REFERENCES track(id),
  sort_key    TEXT NOT NULL,
  added_at    INTEGER NOT NULL,
$_syncColumns
) STRICT;
CREATE INDEX idx_playlist_item_order ON playlist_item(playlist_id, sort_key);

CREATE TABLE tag (
  id    TEXT PRIMARY KEY,
  name  TEXT NOT NULL,
  color INTEGER,
$_syncColumns
) STRICT;

CREATE TABLE track_tag (
  id       TEXT PRIMARY KEY,
  track_id TEXT NOT NULL REFERENCES track(id),
  tag_id   TEXT NOT NULL REFERENCES tag(id),
$_syncColumns
) STRICT;

CREATE TABLE playlist_tag (
  id          TEXT PRIMARY KEY,
  playlist_id TEXT NOT NULL REFERENCES playlist(id),
  tag_id      TEXT NOT NULL REFERENCES tag(id),
$_syncColumns
) STRICT;

-- Likes/Favoriten je Dienst.
CREATE TABLE library_item (
  id          TEXT PRIMARY KEY,
  entity_type TEXT NOT NULL CHECK (entity_type IN ('track', 'album', 'artist')),
  entity_id   TEXT NOT NULL,
  service     TEXT NOT NULL,
  saved_at    INTEGER NOT NULL,
$_syncColumns
) STRICT;
CREATE UNIQUE INDEX idx_library_item_unique ON library_item(entity_type, entity_id, service);

-- ── Sync zu Diensten ──────────────────────────────────────────────────────
CREATE TABLE sync_target (
  id                        TEXT PRIMARY KEY,
  playlist_id               TEXT NOT NULL REFERENCES playlist(id),
  service                   TEXT NOT NULL,
  remote_playlist_id        TEXT,
  mode                      TEXT NOT NULL CHECK (mode IN ('mirror', 'append')),
  last_synced_snapshot_json TEXT,
  last_synced_at            INTEGER,
$_syncColumns
) STRICT;

CREATE TABLE sync_run (
  id               TEXT PRIMARY KEY,
  sync_target_id   TEXT NOT NULL REFERENCES sync_target(id),
  started_at       INTEGER NOT NULL,
  finished_at      INTEGER,
  status           TEXT NOT NULL,
  added            INTEGER NOT NULL DEFAULT 0,
  removed          INTEGER NOT NULL DEFAULT 0,
  unavailable_json TEXT,
  log              TEXT
) STRICT;

-- ── Historie & Player ─────────────────────────────────────────────────────
CREATE TABLE play_event (
  id                TEXT PRIMARY KEY,
  track_id          TEXT REFERENCES track(id),
  service_track_uri TEXT,
  ts                INTEGER NOT NULL,
  ms_played         INTEGER NOT NULL,
  source            TEXT NOT NULL,
  platform          TEXT,
  skipped           INTEGER,
  reason_start      TEXT,
  reason_end        TEXT,
  title             TEXT,
  artist            TEXT,
  album             TEXT,
$_syncColumns
) STRICT;
CREATE INDEX idx_play_event_ts    ON play_event(ts);
CREATE INDEX idx_play_event_track ON play_event(track_id);

CREATE TABLE audio_source_map (
  id         TEXT PRIMARY KEY,
  track_id   TEXT NOT NULL REFERENCES track(id),
  source     TEXT NOT NULL,
  source_ref TEXT NOT NULL,
  confidence REAL NOT NULL,
  status     TEXT NOT NULL,
$_syncColumns
) STRICT;
CREATE UNIQUE INDEX idx_audio_source_unique ON audio_source_map(track_id, source);

-- ── Nur lokal: Jobs, Undo, Änderungsprotokoll ─────────────────────────────
CREATE TABLE job (
  id           TEXT PRIMARY KEY,
  type         TEXT NOT NULL,
  payload_json TEXT NOT NULL,
  status       TEXT NOT NULL CHECK (status IN ('queued', 'running', 'paused', 'done', 'failed', 'cancelled')),
  progress     REAL NOT NULL DEFAULT 0,
  error        TEXT,
  created_at   INTEGER NOT NULL,
  updated_at   INTEGER NOT NULL
) STRICT;

CREATE TABLE undo_log (
  id          TEXT PRIMARY KEY,
  action      TEXT NOT NULL,
  before_json TEXT,
  after_json  TEXT,
  ts          INTEGER NOT NULL
) STRICT;

CREATE TABLE change_log (
  seq                 INTEGER PRIMARY KEY AUTOINCREMENT,
  entity              TEXT NOT NULL,
  entity_id           TEXT NOT NULL,
  op                  TEXT NOT NULL CHECK (op IN ('insert', 'update', 'delete')),
  changed_fields_json TEXT,
  hlc                 TEXT NOT NULL,
  device_id           TEXT NOT NULL,
  pushed              INTEGER NOT NULL DEFAULT 0
);
CREATE INDEX idx_change_log_unpushed ON change_log(pushed, seq);
''';
