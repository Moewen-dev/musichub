// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'MusicHub';

  @override
  String get navLibrary => 'Bibliothek';

  @override
  String get navPlaylists => 'Playlists';

  @override
  String get navReview => 'Prüfliste';

  @override
  String get navSync => 'Sync';

  @override
  String get navStats => 'Statistiken';

  @override
  String get navSettings => 'Einstellungen';

  @override
  String updateAvailable(String version) {
    return 'MusicHub $version ist verfügbar.';
  }

  @override
  String get updateLater => 'Später';

  @override
  String get updateDownload => 'Herunterladen';

  @override
  String get jobSpotifyImport => 'Spotify-Import';

  @override
  String get jobSpotifyExportImport => 'Import Spotify-Datenexport';

  @override
  String get jobSpotifyHistoryImport => 'Import Spotify-Hörhistorie';

  @override
  String get jobTidalImport => 'Tidal-Import';

  @override
  String get jobLastfmImport => 'Last.fm-Import';

  @override
  String get jobLastfmDurations => 'Songlängen von Last.fm';

  @override
  String get jobMatchRun => 'Abgleich';

  @override
  String jobDone(String label) {
    return '$label abgeschlossen';
  }

  @override
  String jobCancelled(String label) {
    return '$label abgebrochen';
  }

  @override
  String jobFailed(String label, String error) {
    return '$label fehlgeschlagen: $error';
  }

  @override
  String get unknownError => 'unbekannter Fehler';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get undo => 'Rückgängig';

  @override
  String get nothingToUndo => 'Nichts rückgängig zu machen';

  @override
  String undoneAction(String action) {
    return 'Rückgängig: $action';
  }

  @override
  String get splitWhichVersion =>
      'Welche Fassung soll ein eigener Song werden?';

  @override
  String splitDone(String title) {
    return '„$title“ ist jetzt ein eigener Song';
  }

  @override
  String get save => 'Speichern';

  @override
  String get nameLabel => 'Name';

  @override
  String addToPlaylistTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Songs zu Playlist hinzufügen',
      one: 'Zu Playlist hinzufügen',
    );
    return '$_temp0';
  }

  @override
  String get newPlaylistEllipsis => 'Neue Playlist …';

  @override
  String songCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Songs',
      one: '1 Song',
    );
    return '$_temp0';
  }

  @override
  String get newPlaylist => 'Neue Playlist';

  @override
  String get create => 'Anlegen';

  @override
  String addedToPlaylist(String name) {
    return 'Zu „$name“ hinzugefügt';
  }

  @override
  String get actions => 'Aktionen';

  @override
  String get addToPlaylistEllipsis => 'Zu Playlist hinzufügen …';

  @override
  String get tagsEllipsis => 'Tags …';

  @override
  String listenIn(String service) {
    return 'In $service anhören';
  }

  @override
  String get splitEllipsis => 'Aufteilen …';

  @override
  String get removeFromPlaylist => 'Aus Playlist entfernen';

  @override
  String tagsChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tags von $count Songs geändert',
      one: 'Tags geändert',
    );
    return '$_temp0';
  }

  @override
  String get tagsUpdated => 'Tags aktualisiert';

  @override
  String tagsDialogTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tags für $count Songs',
      one: 'Tags',
    );
    return '$_temp0';
  }

  @override
  String get newTag => 'Neuer Tag';

  @override
  String get createTag => 'Tag anlegen';

  @override
  String get noTagsYet => 'Noch keine Tags.';

  @override
  String get done => 'Fertig';

  @override
  String get manageTags => 'Tags verwalten';

  @override
  String get noTagsYetHint =>
      'Noch keine Tags. Vergib sie über das Menü ⋮ an einem Song.';

  @override
  String get rename => 'Umbenennen';

  @override
  String get renameTag => 'Tag umbenennen';

  @override
  String get delete => 'Löschen';

  @override
  String deleteTagTitle(String name) {
    return 'Tag „$name“ löschen?';
  }

  @override
  String get deleteTagText =>
      'Der Tag wird von allen Songs entfernt. Die Songs bleiben erhalten.';

  @override
  String get close => 'Schließen';

  @override
  String mergedSong(String title) {
    return '„$title“ zusammengeführt';
  }

  @override
  String get songFallback => 'Song';

  @override
  String get markedNoDuplicates => 'Als „keine Duplikate“ markiert';

  @override
  String get searchingDuplicates => 'Suche doppelte Songs …';

  @override
  String get noDuplicatesFound => 'Keine doppelten Songs gefunden.';

  @override
  String duplicateHeader(int percent, String reason) {
    return '$percent % · $reason · Welcher Song bleibt?';
  }

  @override
  String get notDuplicates => 'Keine Duplikate';

  @override
  String get merge => 'Zusammenführen';

  @override
  String playlistCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Playlists',
      one: '1 Playlist',
    );
    return '$_temp0';
  }

  @override
  String get originSpotify => 'aus Spotify';

  @override
  String get originSpotifyExport => 'aus Spotify-Datenexport';

  @override
  String get originTidal => 'aus Tidal';

  @override
  String get originOwn => 'Eigene';

  @override
  String get renamePlaylist => 'Playlist umbenennen';

  @override
  String deleteNamedTitle(String name) {
    return '„$name“ löschen?';
  }

  @override
  String get deletePlaylistText =>
      'Die Playlist wird gelöscht. Die Songs bleiben in deiner Bibliothek.';

  @override
  String deletedNamed(String name) {
    return '„$name“ gelöscht';
  }

  @override
  String get copyAsOwnPlaylist => 'Als eigene Playlist kopieren';

  @override
  String get copy => 'Kopieren';

  @override
  String moveToFolderTitle(String name) {
    return '„$name“ verschieben nach';
  }

  @override
  String get newFolderEllipsis => 'Neuer Ordner …';

  @override
  String get noFolder => 'Kein Ordner (oberste Ebene)';

  @override
  String get newFolder => 'Neuer Ordner';

  @override
  String get renameFolder => 'Ordner umbenennen';

  @override
  String deleteFolderTitle(String name) {
    return 'Ordner „$name“ löschen?';
  }

  @override
  String get deleteFolderText =>
      'Die Playlists darin bleiben erhalten und stehen danach wieder auf oberster Ebene.';

  @override
  String folderDeleted(String name) {
    return 'Ordner „$name“ gelöscht';
  }

  @override
  String get folderActions => 'Ordner-Aktionen';

  @override
  String byOwner(String owner) {
    return 'von $owner';
  }

  @override
  String get playlistNotReadable =>
      'Inhalte per API nicht lesbar – in Spotify in eine eigene Playlist kopieren';

  @override
  String get playlistActions => 'Playlist-Aktionen';

  @override
  String get moveToFolderEllipsis => 'In Ordner verschieben …';

  @override
  String removedNamed(String name) {
    return '„$name“ entfernt';
  }

  @override
  String get importedPlaylistHint =>
      'Importierte Playlist: wird bei jedem Import aus dem Dienst übernommen. Zum Bearbeiten eine eigene Kopie anlegen.';

  @override
  String get playlistEmptyHint =>
      'Noch leer. Füge Songs in der Bibliothek über das Menü ⋮ → „Zu Playlist hinzufügen“ hinzu.';

  @override
  String get noPlaylistsYet =>
      'Noch keine Playlists. Lege eine an oder importiere sie über die Einstellungen.';

  @override
  String get sortArtist => 'Künstler';

  @override
  String get sortTitle => 'Titel';

  @override
  String get sortAlbum => 'Album';

  @override
  String get sortDuration => 'Dauer';

  @override
  String get sortAdded => 'Hinzugefügt';

  @override
  String get filterByTag => 'Nach Tag filtern';

  @override
  String get allSongs => 'Alle Songs';

  @override
  String get manageTagsEllipsis => 'Tags verwalten …';

  @override
  String get tags => 'Tags';

  @override
  String get selectAll => 'Alle auswählen';

  @override
  String get selectAllMatches => 'Alle Treffer auswählen';

  @override
  String selectedCount(int count) {
    return '$count ausgewählt';
  }

  @override
  String get addToPlaylist => 'Zu Playlist hinzufügen';

  @override
  String get clearSelection => 'Auswahl aufheben';

  @override
  String get libraryEmptyTitle => 'Deine Bibliothek ist noch leer';

  @override
  String get libraryEmptyHint =>
      'Verbinde Spotify oder importiere deinen Spotify-Datenexport.';

  @override
  String get toSettings => 'Zu den Einstellungen';

  @override
  String get librarySearchHint => 'Titel, Künstler oder Album suchen';

  @override
  String get clearSearch => 'Suche leeren';

  @override
  String sortBy(String field) {
    return 'Sortieren: $field';
  }

  @override
  String get ascending => 'Aufsteigend';

  @override
  String get descending => 'Absteigend';

  @override
  String songsOfTotal(int count, int total) {
    return '$count von $total Songs';
  }

  @override
  String get matchAccepted => 'Zuordnung übernommen';

  @override
  String get markedMissing => 'Als „gibt es dort nicht“ markiert';

  @override
  String get matchingTitle => 'Abgleich';

  @override
  String get nothingToReview => 'Nichts zu prüfen';

  @override
  String toReviewCount(int count) {
    return 'Zu prüfen ($count)';
  }

  @override
  String get reviewEmptyHint =>
      'Unsichere Zuordnungen erscheinen hier, nachdem ein Abgleich gelaufen ist.';

  @override
  String get duplicateSongs => 'Doppelte Songs';

  @override
  String toService(String service) {
    return 'Nach $service';
  }

  @override
  String availableThere(int available, int total) {
    return '$available von $total Songs dort verfügbar';
  }

  @override
  String get noSongsInLibrary => 'Noch keine Songs in der Bibliothek.';

  @override
  String get allSongsMatched => 'Alle Songs sind abgeglichen.';

  @override
  String matchWith(String service) {
    return 'Mit $service abgleichen';
  }

  @override
  String get localOnly => 'Nur lokal';

  @override
  String get searchMissingAgain => 'Nicht Gefundenes erneut suchen';

  @override
  String connectToSearch(String service) {
    return 'Für die Suche in $service erst in den Einstellungen verbinden. „Nur lokal“ vergleicht mit bereits importierten $service-Songs.';
  }

  @override
  String fromService(String service) {
    return 'Aus $service';
  }

  @override
  String matchedConfirmed(int count) {
    return 'Zugeordnet ($count bestätigt)';
  }

  @override
  String get matched => 'Zugeordnet';

  @override
  String get toReview => 'Zu prüfen';

  @override
  String get notAvailableThere => 'Gibt es dort nicht';

  @override
  String get stillOpen => 'Noch offen';

  @override
  String searchedIn(String service) {
    return 'In deiner Bibliothek → gesucht in $service';
  }

  @override
  String get accept => 'Übernehmen';

  @override
  String get syncLog => 'Protokoll';

  @override
  String get syncIntro => 'Deine Playlists in anderen Diensten aktuell halten.';

  @override
  String get favoriteSongs => 'Lieblingssongs';

  @override
  String transferFavorites(String service) {
    return 'Lieblingssongs nach $service übertragen';
  }

  @override
  String get lastAttemptFailed => 'Letzter Versuch fehlgeschlagen';

  @override
  String get neverTransferred => 'Noch nie übertragen';

  @override
  String lastSynced(String when) {
    return 'Zuletzt $when';
  }

  @override
  String get appendOnly => 'nur hinzufügen';

  @override
  String syncTo(String service) {
    return 'Nach $service synchronisieren';
  }

  @override
  String get synchronize => 'Synchronisieren';

  @override
  String get noSyncTargetsTitle => 'Noch keine Playlist wird übertragen';

  @override
  String get noSyncTargetsHint =>
      'Öffne eine Playlist und wähle „In Dienst übertragen …“. Sie erscheint dann hier.';

  @override
  String get toPlaylists => 'Zu den Playlists';

  @override
  String get notTransferredAnywhere => 'Wird in keinen Dienst übertragen';

  @override
  String get transferToServiceEllipsis => 'In Dienst übertragen …';

  @override
  String get neverTransferredLower => 'noch nie übertragen';

  @override
  String lastSyncedLower(String when) {
    return 'zuletzt $when';
  }

  @override
  String get syncTarget => 'Sync-Ziel';

  @override
  String get appendOnlyLong => 'Nur hinzufügen, nie entfernen';

  @override
  String get removeSyncTarget => 'Sync-Ziel entfernen';

  @override
  String get removeSyncTargetTitle => 'Sync-Ziel entfernen?';

  @override
  String removeSyncTargetText(String service) {
    return 'Die Playlist in $service bleibt bestehen, wird aber nicht mehr aktualisiert.';
  }

  @override
  String get remove => 'Entfernen';

  @override
  String get transferToService => 'In Dienst übertragen';

  @override
  String serviceNotConnected(String service) {
    return '$service ist nicht verbunden (Einstellungen).';
  }

  @override
  String createPlaylistIn(String service) {
    return 'Neue Playlist in $service anlegen';
  }

  @override
  String linkWith(String name) {
    return 'Mit „$name“ verknüpfen';
  }

  @override
  String overwrittenOnFirstSync(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Songs',
      one: '1 Song',
    );
    return '$_temp0 · wird beim ersten Sync überschrieben';
  }

  @override
  String get continueToPreview => 'Weiter zur Vorschau';

  @override
  String loadingStateIn(String service) {
    return 'Lade Stand in $service …';
  }

  @override
  String get starting => 'Starte …';

  @override
  String syncToTitle(String service) {
    return 'Sync nach $service';
  }

  @override
  String errorWith(String error) {
    return 'Fehler: $error';
  }

  @override
  String get reload => 'Neu laden';

  @override
  String syncResult(int added, int removed, int moved) {
    return 'Fertig: $added hinzugefügt, $removed entfernt, $moved verschoben.';
  }

  @override
  String syncResultAdopted(
    int added,
    int removed,
    int moved,
    int adopted,
    String service,
  ) {
    return 'Fertig: $added hinzugefügt, $removed entfernt, $moved verschoben, $adopted Änderung(en) aus $service übernommen.';
  }

  @override
  String get syncNotVerified =>
      'Der Stand im Dienst weicht noch ab. Beim nächsten Sync wird neu verglichen.';

  @override
  String andMore(int count) {
    return '… und $count weitere';
  }

  @override
  String playlistWillBeCreated(String service) {
    return 'Die Playlist wird in $service neu angelegt.';
  }

  @override
  String get allInSync => 'Alles synchron – nichts zu tun.';

  @override
  String diffAdd(int count) {
    return '$count hinzufügen';
  }

  @override
  String diffRemove(int count) {
    return '$count entfernen';
  }

  @override
  String diffMove(int count) {
    return '$count umsortieren';
  }

  @override
  String diffExternal(int count, String service) {
    return '$count Änderung(en) direkt in $service';
  }

  @override
  String importedChangesOverwritten(String service) {
    return 'Importierte Playlist: Änderungen in $service werden überschrieben.';
  }

  @override
  String get addedLower => 'hinzugefügt';

  @override
  String get removedLower => 'entfernt';

  @override
  String get discard => 'Verwerfen';

  @override
  String notAvailableIn(int count, String service) {
    return '$count nicht in $service verfügbar';
  }

  @override
  String get notAvailableHint =>
      'Nicht zugeordnet oder dort nicht abspielbar. Zuordnen lässt sich in der Prüfliste.';

  @override
  String allowAdoptExisting(String service) {
    return 'Die vorhandene Playlist in $service darf an diese angepasst werden.';
  }

  @override
  String get backupBeforeSync => 'Vorher wird automatisch ein Backup angelegt.';

  @override
  String get syncLogTitle => 'Sync-Protokoll';

  @override
  String get noSyncRuns => 'Noch keine Sync-Vorgänge.';

  @override
  String get allSongsTransferred => 'Alle Songs übertragen.';

  @override
  String get notTransferred => 'Nicht übertragen:';

  @override
  String favoritesTo(String service) {
    return 'Lieblingssongs nach $service';
  }

  @override
  String favoritesSaved(int count, String service) {
    return '$count Lieblingssong(s) in $service gespeichert.';
  }

  @override
  String favoritesAllSaved(String service) {
    return 'Alle zugeordneten Lieblingssongs sind schon in $service gespeichert.';
  }

  @override
  String favoritesToAdd(int count, String service) {
    return '$count Lieblingssong(s) aus anderen Diensten werden in $service gespeichert, älteste zuerst. Entfernt wird nichts.';
  }

  @override
  String favoritesUnresolved(int count, String service) {
    return '$count Song(s) sind $service noch nicht zugeordnet (erst abgleichen).';
  }

  @override
  String get transfer => 'Übertragen';

  @override
  String get clientIdSaved => 'Client-ID gespeichert';

  @override
  String get connected => 'Verbunden';

  @override
  String connectedAs(String user) {
    return 'Verbunden als $user';
  }

  @override
  String likedInLibrary(int count) {
    return '$count Lieblingssongs in der Bibliothek';
  }

  @override
  String get notConnected => 'Nicht verbunden';

  @override
  String get notSetUp => 'Noch nicht eingerichtet';

  @override
  String get setupOnce => 'Einrichtung (einmalig)';

  @override
  String get enterRedirectUri => 'Diese Redirect-URI eintragen:';

  @override
  String get redirectUriCopied => 'Redirect-URI kopiert';

  @override
  String get pasteClientId => 'Die Client-ID der App hier einfügen:';

  @override
  String clientIdLabel(String service) {
    return '$service-Client-ID';
  }

  @override
  String openDeveloperPortal(String service) {
    return '$service-Entwicklerportal öffnen';
  }

  @override
  String get loginFailed => 'Anmeldung fehlgeschlagen';

  @override
  String connectWith(String service) {
    return 'Mit $service verbinden';
  }

  @override
  String importLibrary(String service) {
    return '$service-Bibliothek importieren';
  }

  @override
  String get disconnectFailed => 'Trennen fehlgeschlagen';

  @override
  String get disconnect => 'Trennen';

  @override
  String get passwordTooShort => 'Bitte mindestens 8 Zeichen.';

  @override
  String get passwordsDiffer => 'Die beiden Passwörter sind verschieden.';

  @override
  String get passwordWrong => 'Das Passwort ist falsch.';

  @override
  String somethingFailed(String error) {
    return 'Das hat nicht geklappt: $error';
  }

  @override
  String get forgotPassword => 'Passwort vergessen?';

  @override
  String get forgotPasswordText =>
      'Dann lassen sich die gespeicherten Anmeldungen nicht mehr öffnen. Du kannst ein neues Passwort festlegen und dich bei Spotify, Tidal und Last.fm neu anmelden. Deine Musikbibliothek bleibt erhalten.';

  @override
  String get resetSignIns => 'Anmeldungen zurücksetzen';

  @override
  String get unlockTitle => 'MusicHub entsperren';

  @override
  String get noKeyringTitle => 'Kein Schlüsselspeicher gefunden';

  @override
  String get unlockText =>
      'Deine Anmeldungen bei Spotify, Tidal und Last.fm sind mit einem Passwort geschützt.';

  @override
  String get noKeyringText =>
      'MusicHub speichert Anmeldungen normalerweise im Schlüsselspeicher des Systems (GNOME Keyring oder KWallet). Der läuft hier nicht. Du kannst die Anmeldungen stattdessen mit einem Passwort verschlüsseln; das fragt MusicHub dann bei jedem Start ab.';

  @override
  String get password => 'Passwort';

  @override
  String get repeatPassword => 'Passwort wiederholen';

  @override
  String get unlock => 'Entsperren';

  @override
  String get setPassword => 'Passwort festlegen';

  @override
  String get continueWithoutSaving =>
      'Ohne Speichern weiter (Anmeldungen gelten bis zum Beenden)';

  @override
  String get keyringTip =>
      'Tipp: Mit installiertem gnome-keyring (oder KWallet) braucht MusicHub kein eigenes Passwort.';

  @override
  String get lastfmEnterUser => 'Bitte deinen Last.fm-Nutzernamen eingeben.';

  @override
  String get lastfmKeyFormat =>
      'Ein Last.fm-API-Key besteht aus 32 Zeichen (0–9, a–f).';

  @override
  String lastfmConnected(String user, int count) {
    return 'Last.fm verbunden: $user ($count Scrobbles)';
  }

  @override
  String get lastfmDeleteTitle => 'Last.fm-Daten löschen?';

  @override
  String get lastfmDeleteText =>
      'Alle aus Last.fm importierten Scrobbles werden aus den Statistiken entfernt. Ein erneuter Import holt sie wieder.';

  @override
  String scrobblesDeleted(int count) {
    return '$count Scrobbles gelöscht';
  }

  @override
  String connectedAsLower(String user) {
    return 'verbunden als $user';
  }

  @override
  String get notSetUpLower => 'nicht eingerichtet';

  @override
  String get lastfmIntro =>
      'Für die Tidal-Hörhistorie: Tidal scrobbelt zu Last.fm (in der Tidal-App unter Einstellungen → Last.fm verbinden). Die App liest die Scrobbles mit deinem eigenen API-Key.';

  @override
  String get lastfmKeyHowto =>
      'API-Key anlegen: auf last.fm/api/account/create ein Formular ausfüllen (Name z. B. „MusicHub privat“, Callback leer lassen). Angezeigt wird der „API key“.';

  @override
  String get createApiKey => 'API-Key anlegen';

  @override
  String get lastfmUser => 'Last.fm-Nutzername';

  @override
  String get apiKey => 'API-Key';

  @override
  String get connect => 'Verbinden';

  @override
  String get nothingImported => 'Noch nichts importiert.';

  @override
  String scrobblesImported(int count, String date) {
    return '$count Scrobbles importiert, neuester vom $date.';
  }

  @override
  String get importHistory => 'Hörhistorie importieren';

  @override
  String get fetchNewScrobbles => 'Neue Scrobbles holen';

  @override
  String get lastfmDeleteData => 'Last.fm-Daten löschen';

  @override
  String get spotifyExportZip => 'Spotify-Datenexport (ZIP)';

  @override
  String backupCreated(String file) {
    return 'Backup erstellt: $file';
  }

  @override
  String backupFailed(String error) {
    return 'Backup fehlgeschlagen: $error';
  }

  @override
  String upToDate(String version) {
    return 'MusicHub ist aktuell (Version $version).';
  }

  @override
  String versionAvailable(String version) {
    return 'Version $version ist verfügbar';
  }

  @override
  String youHaveVersion(String version) {
    return 'Du hast Version $version.';
  }

  @override
  String get textFile => 'Textdatei';

  @override
  String get errorReportSaved =>
      'Fehlerbericht gespeichert. Du kannst die Datei jetzt weitergeben.';

  @override
  String errorReportFailed(String error) {
    return 'Fehlerbericht konnte nicht gespeichert werden: $error';
  }

  @override
  String get secretsSystem => 'Schlüsselspeicher des Systems';

  @override
  String get secretsPassword => 'mit deinem Passwort verschlüsselt';

  @override
  String get secretsSession => 'nur bis zum Beenden (nicht gespeichert)';

  @override
  String get secretsLocked => 'gesperrt';

  @override
  String get servicesSection => 'Dienste';

  @override
  String get tidalSetupSteps =>
      'Im Tidal-Developer-Portal eine App anlegen und die Scopes „user.read, collection.read/write, playlists.read/write, search.read“ aktivieren.';

  @override
  String get spotifySetupSteps =>
      'Im Spotify-Developer-Dashboard eine App anlegen (Web API auswählen).';

  @override
  String get spotifyPremiumNote =>
      'Hinweis: Spotify verlangt für eigene Entwickler-Apps ein Premium-Abo des App-Besitzers. Ohne Premium: den Datenexport importieren.';

  @override
  String get importDataExport => 'Datenexport importieren (ZIP)';

  @override
  String get importHistoryFile => 'Hörhistorie importieren (ZIP/JSON)';

  @override
  String get languageSection => 'Sprache';

  @override
  String get language => 'Sprache';

  @override
  String get languageSystem => 'Systemsprache';

  @override
  String get dataSection => 'Daten';

  @override
  String get createBackupNow => 'Backup jetzt erstellen';

  @override
  String get noBackupsYet => 'Noch keine Backups';

  @override
  String backupsAvailable(int count) {
    return '$count Backup(s) vorhanden';
  }

  @override
  String get database => 'Datenbank';

  @override
  String schemaVersion(int version) {
    return 'Schema-Version $version';
  }

  @override
  String get dataFolder => 'Datenordner';

  @override
  String get helpSection => 'Hilfe & Info';

  @override
  String get openSetupWizard => 'Einrichtungsassistent öffnen';

  @override
  String get openSetupWizardHint => 'Dienste Schritt für Schritt verbinden';

  @override
  String get exportErrorReport => 'Fehlerbericht exportieren';

  @override
  String get exportErrorReportHint =>
      'Protokoll ohne Anmeldedaten, Namen oder Songs, zum Weitergeben bei Problemen';

  @override
  String versionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get updateCheckOff => 'Update-Prüfung in diesem Build aus';

  @override
  String get checkForUpdates => 'Nach Updates suchen';

  @override
  String get signInsStored => 'Anmeldungen gespeichert';

  @override
  String get deviceId => 'Geräte-ID';

  @override
  String get spotifyHistoryFiles => 'Spotify-Hörhistorie (ZIP oder JSON)';

  @override
  String get rangeLast4Weeks => 'letzte 4 Wochen';

  @override
  String get rangeLast6Months => 'letzte 6 Monate';

  @override
  String get rangeLast12Months => 'letzte 12 Monate';

  @override
  String get rangeAllTime => 'gesamt';

  @override
  String get noneInLibrary =>
      'Keiner dieser Songs ist in der Bibliothek – nichts zu speichern.';

  @override
  String topSongsPlaylistName(String range) {
    return 'Top-Songs ($range)';
  }

  @override
  String playlistCreated(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Songs',
      one: '1 Song',
    );
    return 'Playlist „$name“ mit $_temp0 angelegt.';
  }

  @override
  String playlistCreatedSkipped(String name, int count, int skipped) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Songs',
      one: '1 Song',
    );
    return 'Playlist „$name“ mit $_temp0 angelegt ($skipped ohne Bibliothekseintrag übersprungen).';
  }

  @override
  String get bucketDay => 'Tag';

  @override
  String get bucketWeek => 'Woche';

  @override
  String get bucketMonth => 'Monat';

  @override
  String get bucketYear => 'Jahr';

  @override
  String minPlaySeconds(int seconds) {
    return 'Spotify-Wiedergabe zählt ab $seconds s';
  }

  @override
  String get lastfmOnlyGapDays => 'Last.fm nur für Tage ohne Spotify-Daten';

  @override
  String get importSpotifyHistoryEllipsis =>
      'Spotify-Hörhistorie importieren …';

  @override
  String get preset4Weeks => '4 Wochen';

  @override
  String get preset6Months => '6 Monate';

  @override
  String get preset12Months => '12 Monate';

  @override
  String get presetAll => 'Gesamt';

  @override
  String get statPlays => 'Wiedergaben';

  @override
  String get statListeningTime => 'Hörzeit';

  @override
  String get statSongs => 'Songs';

  @override
  String get statArtists => 'Künstler';

  @override
  String get statAlbums => 'Alben';

  @override
  String listeningTimePer(String bucket) {
    return 'Hörzeit je $bucket';
  }

  @override
  String get saveAsPlaylist => 'Als Playlist speichern';

  @override
  String get noPlaysInRange => 'Keine Wiedergaben in diesem Zeitraum.';

  @override
  String get dataFromLastfm => 'Daten von Last.fm';

  @override
  String get noHistoryYet => 'Noch keine Hörhistorie';

  @override
  String get noHistoryHint =>
      'Importiere deine Spotify-Hörhistorie (Datenexport „Erweiterte Streaming-Historie“, ZIP oder die JSON-Dateien) oder verbinde Last.fm für die Tidal-Historie.';

  @override
  String get importSpotifyHistory => 'Spotify-Hörhistorie importieren';

  @override
  String get setUpLastfm => 'Last.fm einrichten';

  @override
  String weekFrom(String date) {
    return 'Woche ab $date';
  }

  @override
  String playsCount(String count) {
    return '$count Wiedergaben';
  }

  @override
  String get noData => 'Keine Daten';

  @override
  String get wizardTitle => 'MusicHub einrichten';

  @override
  String get setUpLater => 'Später einrichten';

  @override
  String stepOf(int step, int total) {
    return 'Schritt $step von $total';
  }

  @override
  String get back => 'Zurück';

  @override
  String get letsGo => 'Los geht’s';

  @override
  String get next => 'Weiter';

  @override
  String get welcomeTitle => 'Willkommen bei MusicHub';

  @override
  String get welcomeText =>
      'MusicHub holt deine Musik aus Spotify und Tidal an einen Ort. Dort kannst du sie sortieren, Playlists pflegen und sie wieder an Tidal (später auch Spotify) schicken. Dazu kommen Statistiken zu deiner Hörhistorie.';

  @override
  String get welcomeDevAppHint =>
      'Spotify und Tidal lassen fremde Programme nur über eine eigene „Entwickler-App“ zu. Die legst du einmalig auf deren Webseiten an; das ist kostenlos und dauert je Dienst etwa 5 Minuten. Der Assistent zeigt dir jeden Schritt. Deine Daten bleiben auf diesem Computer.';

  @override
  String get welcomeSkipHint =>
      'Du kannst jeden Schritt überspringen und später unter „Einstellungen“ nachholen.';

  @override
  String get whichServices => 'Welche Dienste nutzt du?';

  @override
  String get chooseServices => 'Wähle alles, was du einrichten möchtest.';

  @override
  String get optionTidal =>
      'Bibliothek importieren und Playlists zu Tidal synchronisieren.';

  @override
  String get optionSpotifyApiTitle => 'Spotify (Verbindung)';

  @override
  String get optionSpotifyApi =>
      'Bibliothek direkt aus Spotify laden. Braucht eine Entwickler-App: entweder deine eigene (mit Premium) oder die Client-ID von jemandem, der dich eingetragen hat.';

  @override
  String get optionSpotifyExportTitle => 'Spotify (Datenexport)';

  @override
  String get optionSpotifyExport =>
      'Ohne Premium: Bibliothek und Hörhistorie aus dem Datenexport von Spotify einlesen.';

  @override
  String get optionLastfm =>
      'Hörhistorie aus Last.fm-Scrobbles, z. B. für Tidal. Für Statistiken.';

  @override
  String get spotifyExportTitle => 'Spotify-Datenexport';

  @override
  String get spotifyExportIntro =>
      'Spotify gibt dir auf Anfrage eine Kopie deiner Daten. Damit kommen Lieblingssongs, Playlists und Hörhistorie ohne Entwickler-App und ohne Premium in MusicHub.';

  @override
  String get haveFilesAlready => 'Du hast die Dateien schon?';

  @override
  String get spotifyAccountDataZip => 'Spotify-Kontodaten (ZIP)';

  @override
  String get importAccountData => 'Kontodaten importieren (ZIP)';

  @override
  String get exportLaterHint =>
      'Sonst: später unter Einstellungen → Spotify importieren, sobald die E-Mail von Spotify da ist.';

  @override
  String get lastfmWizardIntro =>
      'Tidal gibt keine Hörhistorie heraus. Wenn Tidal zu Last.fm „scrobbelt“ (in der Tidal-App unter Einstellungen → Last.fm einschalten), holt MusicHub die Historie von dort.';

  @override
  String connectService(String service) {
    return '$service verbinden';
  }

  @override
  String get connectedContinue => 'Verbunden. Weiter mit „Weiter“.';

  @override
  String connectedAsContinue(String user) {
    return 'Verbunden als $user. Weiter mit „Weiter“.';
  }

  @override
  String get ownDevApp => 'Eigene Entwickler-App';

  @override
  String get getClientId => 'Client-ID bekommen';

  @override
  String get reconnect => 'Neu verbinden';

  @override
  String get connectAndTest => 'Verbinden und testen';

  @override
  String browserLoginOpened(String service) {
    return 'Im Browser hat sich die Anmeldung von $service geöffnet. Melde dich an und bestätige den Zugriff. Danach geht es hier automatisch weiter.';
  }

  @override
  String get browserErrorQuestion => 'Fehlermeldung im Browser?';

  @override
  String get importLastfmHistory => 'Last.fm-Hörhistorie importieren';

  @override
  String get almostDone => 'Fast fertig';

  @override
  String get connectedLower => 'verbunden';

  @override
  String get setUpDoneLower => 'eingerichtet';

  @override
  String get firstImport => 'Erster Import';

  @override
  String get importRunsInBackground =>
      'Der Import läuft im Hintergrund, den Fortschritt siehst du unten im Fenster.';

  @override
  String get afterImportHint =>
      'Nach dem Import: In der „Prüfliste“ den Abgleich starten. Dann weiß MusicHub, welcher Spotify-Song zu welchem Tidal-Song gehört, und kann Playlists übertragen.';

  @override
  String get copied => 'Kopiert';

  @override
  String openSite(String site) {
    return '$site öffnen';
  }

  @override
  String get tidalStep1 =>
      'Öffne das Tidal-Developer-Portal und melde dich mit deinem Tidal-Konto an.';

  @override
  String get tidalStep2 =>
      'Lege eine neue App an („Create new app“). Der Name ist egal, z. B. „MusicHub“.';

  @override
  String get tidalStep3 =>
      'Trage in den Einstellungen der App diese Redirect-URI ein und speichere:';

  @override
  String get tidalStep4 =>
      'Aktiviere die Berechtigungen (Scopes): user.read, collection.read, collection.write, playlists.read, playlists.write und search.read.';

  @override
  String get tidalStep5 =>
      'Kopiere die „Client ID“ der App und füge sie unten ein.';

  @override
  String get spotifyStep1 =>
      'Öffne das Spotify-Developer-Dashboard und melde dich mit deinem Spotify-Konto an. Spotify verlangt dafür ein Premium-Abo.';

  @override
  String get spotifyStep2 =>
      'Klicke auf „Create app“. Name und Beschreibung sind egal, z. B. „MusicHub“.';

  @override
  String get spotifyStep3 =>
      'Trage bei „Redirect URIs“ genau diese Adresse ein und klicke auf „Add“:';

  @override
  String get spotifyStep4 =>
      'Hake bei „Which API/SDKs“ die „Web API“ an, stimme den Bedingungen zu und klicke auf „Save“.';

  @override
  String get spotifyStep5 =>
      'Öffne die App, dann „Settings“, kopiere die „Client ID“ und füge sie unten ein.';

  @override
  String get spotifySharedStep1 =>
      'Jemand mit Spotify Premium hat eine Entwickler-App und gibt dir die Client-ID. Gib dieser Person die E-Mail-Adresse deines Spotify-Kontos.';

  @override
  String get spotifySharedStep2 =>
      'Die Person trägt dich im Spotify-Developer-Dashboard unter „User Management“ ein (bis zu 5 Personen pro App).';

  @override
  String get spotifySharedStep3 =>
      'Füge die Client-ID unten ein und verbinde dich mit deinem eigenen Spotify-Konto.';

  @override
  String get spotifyExportStep1 =>
      'Öffne auf spotify.com die Datenschutz-Einstellungen deines Kontos.';

  @override
  String get openPrivacySettings => 'Datenschutz-Einstellungen öffnen';

  @override
  String get spotifyExportStep2 =>
      'Fordere unter „Deine Daten herunterladen“ die „Kontodaten“ an (Bibliothek und Playlists, kommt nach wenigen Tagen) und die „Erweiterte Streaming-Historie“ (Hörhistorie, kann bis zu 30 Tage dauern).';

  @override
  String get spotifyExportStep3 =>
      'Bestätige die E-Mail von Spotify. Sobald die Daten fertig sind, kommt eine weitere E-Mail mit dem Download (ZIP-Datei).';

  @override
  String get lastfmStep1 =>
      'Lege mit deinem Last.fm-Konto einen kostenlosen API-Key an. Bei „Callback URL“ nichts eintragen.';

  @override
  String get lastfmStep2 =>
      'Trage unten deinen Last.fm-Nutzernamen und den API-Key ein und klicke auf „Verbinden“.';

  @override
  String get troubleRedirect =>
      'Die Redirect-URI im Dashboard stimmt nicht genau. Kopiere sie mit dem Knopf oben, trage sie ein, klicke auf „Add“ und unten auf „Save“.';

  @override
  String get troubleClient =>
      'Die Client-ID ist falsch. Kopiere sie noch einmal aus „Settings“.';

  @override
  String get troubleNotRegistered =>
      'Dein Spotify-Konto fehlt unter „User Management“ der Entwickler-App. Der App-Besitzer muss dich mit der E-Mail-Adresse deines Spotify-Kontos eintragen.';

  @override
  String playlistToService(String name, String service) {
    return '„$name“ → $service';
  }

  @override
  String get errServiceGeneric => 'Der Dienst';

  @override
  String get errLoginCancelled => 'Anmeldung abgebrochen.';

  @override
  String get errAccessDenied =>
      'Du hast den Zugriff im Browser abgelehnt. Starte die Anmeldung neu und klicke dort auf „Zustimmen“.';

  @override
  String errNotConnected(String service) {
    return '$service ist nicht verbunden. Bitte zuerst anmelden.';
  }

  @override
  String get errInvalidClient =>
      'Die Client-ID wird nicht erkannt. Kopiere sie noch einmal aus dem Entwicklerportal (ohne Leerzeichen).';

  @override
  String get errRedirect =>
      'Die Redirect-URI stimmt nicht überein. Trage sie im Entwicklerportal genau so ein, wie MusicHub sie anzeigt, und speichere die App-Einstellungen dort.';

  @override
  String get errInvalidGrant =>
      'Die Anmeldung ist abgelaufen oder wurde widerrufen. Bitte erneut verbinden.';

  @override
  String get errLoginTimeout =>
      'Vom Browser kam keine Rückmeldung. Meist stimmt die Redirect-URI oder die Client-ID nicht. Sieh im Browserfenster nach, ob dort eine Fehlermeldung steht.';

  @override
  String get errState =>
      'Die Anmeldung kam aus einem veralteten Browserfenster. Schließe es und starte die Anmeldung neu.';

  @override
  String errSignInAgain(String service) {
    return '$service: Bitte erneut anmelden.';
  }

  @override
  String errLoginFailed(String details) {
    return 'Anmeldung fehlgeschlagen: $details';
  }

  @override
  String err401(String service) {
    return '$service hat die Anmeldung nicht akzeptiert. Bitte in den Einstellungen trennen und neu verbinden.';
  }

  @override
  String get err403Spotify =>
      'Spotify verweigert den Zugriff. Dein Spotify-Konto muss in der Entwickler-App unter „User Management“ eingetragen sein, und der App-Besitzer braucht Spotify Premium.';

  @override
  String err403(String service) {
    return '$service verweigert den Zugriff. Prüfe im Entwicklerportal, ob alle nötigen Berechtigungen (Scopes) aktiviert sind, und verbinde dich danach neu.';
  }

  @override
  String err404(String service) {
    return '$service kennt den angefragten Eintrag nicht (mehr).';
  }

  @override
  String err429(String service) {
    return '$service meldet zu viele Anfragen. Bitte in ein paar Minuten noch einmal versuchen.';
  }

  @override
  String err5xx(String service) {
    return '$service ist gerade gestört. Bitte später noch einmal versuchen.';
  }

  @override
  String errHttp(String service, int status) {
    return '$service antwortet mit einem Fehler (HTTP $status).';
  }

  @override
  String get errPortInUse =>
      'Der Anmelde-Port ist belegt. Läuft MusicHub zweimal oder eine Anmeldung noch im Hintergrund? Warte kurz oder starte MusicHub neu.';

  @override
  String get errOffline =>
      'Keine Verbindung zum Internet oder zum Dienst. Prüfe deine Internetverbindung.';

  @override
  String get errTls =>
      'Die sichere Verbindung ist fehlgeschlagen. Stimmen Datum und Uhrzeit des Computers?';

  @override
  String errTimeout(String service) {
    return '$service antwortet nicht. Bitte später noch einmal versuchen.';
  }

  @override
  String errHttpException(String details) {
    return 'Keine Verbindung zum Dienst: $details';
  }

  @override
  String errUnexpected(String details) {
    return 'Unerwarteter Fehler: $details';
  }

  @override
  String get lastfmErrKey => 'Der API-Key ist ungültig oder gesperrt.';

  @override
  String get lastfmErrUser => 'Diesen Last.fm-Nutzer gibt es nicht.';

  @override
  String get lastfmErrHidden =>
      'Das Last.fm-Profil verbirgt die Hörhistorie. In Last.fm unter Einstellungen → Datenschutz „Hörhistorie verbergen“ ausschalten und erneut versuchen.';

  @override
  String get lastfmErrRate =>
      'Last.fm bremst gerade (zu viele Anfragen). Bitte später erneut versuchen.';

  @override
  String lastfmErrOther(String message) {
    return 'Last.fm meldet: $message';
  }

  @override
  String get exportNoPath => 'Kein Dateipfad angegeben';

  @override
  String get exportReading => 'Datenexport wird gelesen …';

  @override
  String get exportNoLibrary =>
      'Keine Bibliotheksdaten gefunden. Erwartet wird der Export „Kontodaten“ (enthält YourLibrary.json und Playlist*.json).';

  @override
  String progressFavorites(int done, int total) {
    return 'Lieblingssongs: $done von $total';
  }

  @override
  String progressPlaylist(String name) {
    return 'Playlist: $name';
  }

  @override
  String get exportDone => 'Datenexport importiert';

  @override
  String get exportBadZip =>
      'Die Datei ist kein gültiges ZIP-Archiv oder leer.';

  @override
  String get historyNoFile => 'Keine Datei angegeben';

  @override
  String get historyReading => 'Hörhistorie wird gelesen …';

  @override
  String get historyNotFound =>
      'Keine Hörhistorie gefunden. Erwartet werden Dateien wie „Streaming_History_Audio_….json“, „endsong_….json“ oder „StreamingHistory….json“.';

  @override
  String progressPlays(int done, int total) {
    return 'Wiedergaben: $done von $total';
  }

  @override
  String get progressLinking => 'Songs zuordnen …';

  @override
  String get historyDone => 'Hörhistorie importiert';

  @override
  String get historyBadZip => 'Die Datei ist kein gültiges ZIP-Archiv.';

  @override
  String historyBadJson(String name) {
    return '$name ist keine gültige JSON-Datei.';
  }

  @override
  String get progressSavedAlbums => 'Gespeicherte Alben …';

  @override
  String get progressFollowedArtists => 'Gefolgte Künstler …';

  @override
  String get progressListingPlaylists => 'Playlists werden aufgelistet …';

  @override
  String progressPlaylistOf(int index, int total, String name) {
    return 'Playlist $index/$total: $name';
  }

  @override
  String get progressTidalFavorites => 'Tidal-Favoriten werden gelesen …';

  @override
  String get progressFavoriteAlbums => 'Favoriten-Alben …';

  @override
  String get progressFavoriteArtists => 'Favoriten-Künstler …';

  @override
  String progressNewSongs(String label, int done, int total) {
    return '$label: $done von $total neuen Songs';
  }

  @override
  String get progressFavoriteSongs => 'Favoriten-Songs';

  @override
  String get progressLastfmAll => 'Last.fm: gesamte Historie wird geladen …';

  @override
  String get progressLastfmNew => 'Last.fm: neue Scrobbles …';

  @override
  String progressLastfmPage(int page, int total, int added) {
    return 'Last.fm: Seite $page von $total ($added neu)';
  }

  @override
  String get lastfmImported => 'Last.fm importiert';

  @override
  String progressDurations(int done, int total) {
    return 'Songdauer von Last.fm: $done von $total';
  }

  @override
  String get durationsLoaded => 'Songdauer geladen';

  @override
  String progressMatchPrepare(String service) {
    return 'Abgleich mit $service wird vorbereitet …';
  }

  @override
  String progressMatch(String service, int done, int total) {
    return 'Abgleich mit $service: $done / $total';
  }

  @override
  String get progressComparing => 'Vergleiche …';

  @override
  String progressCreatingPlaylist(String service) {
    return 'Lege Playlist in $service an …';
  }

  @override
  String progressTransferring(int step, int total) {
    return 'Übertrage ($step/$total) …';
  }

  @override
  String get progressVerifying => 'Prüfe Ergebnis …';

  @override
  String get syncLogCreated => 'Playlist angelegt';

  @override
  String syncLogMoved(int count) {
    return '$count verschoben';
  }

  @override
  String syncLogAdopted(int count) {
    return '$count externe Änderung(en) übernommen';
  }

  @override
  String get syncLogNotVerified =>
      'Stand im Dienst weicht vom Soll ab – beim nächsten Sync wird neu verglichen';

  @override
  String undoAdoptedFrom(String service) {
    return 'Änderungen aus $service übernommen';
  }

  @override
  String undoPlaylistCreated(String name) {
    return 'Playlist „$name“ angelegt';
  }

  @override
  String get undoPlaylistRenamed => 'Playlist umbenannt';

  @override
  String get undoPlaylistDeleted => 'Playlist gelöscht';

  @override
  String get undoPlaylistCopied => 'Playlist kopiert';

  @override
  String undoSongsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Songs hinzugefügt',
      one: 'Song hinzugefügt',
    );
    return '$_temp0';
  }

  @override
  String undoSongsRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Songs entfernt',
      one: 'Song entfernt',
    );
    return '$_temp0';
  }

  @override
  String get undoSongMoved => 'Song verschoben';

  @override
  String undoFolderCreated(String name) {
    return 'Ordner „$name“ angelegt';
  }

  @override
  String get undoFolderRenamed => 'Ordner umbenannt';

  @override
  String get undoFolderDeleted => 'Ordner gelöscht';

  @override
  String get undoPlaylistMoved => 'Playlist verschoben';

  @override
  String undoTagCreated(String name) {
    return 'Tag „$name“ angelegt';
  }

  @override
  String get undoTagRenamed => 'Tag umbenannt';

  @override
  String get undoTagDeleted => 'Tag gelöscht';

  @override
  String undoTagAssigned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tag an $count Songs vergeben',
      one: 'Tag vergeben',
    );
    return '$_temp0';
  }

  @override
  String undoTagRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tag von $count Songs entfernt',
      one: 'Tag entfernt',
    );
    return '$_temp0';
  }

  @override
  String get dupReasonMatch => 'Zuordnung beim Abgleich';

  @override
  String get dupReasonIsrc => 'gleiche ISRC';

  @override
  String get dupReasonTitleArtist => 'gleicher Titel und Künstler';

  @override
  String get undoSongsMerged => 'Songs zusammengeführt';

  @override
  String get undoSongSplit => 'Song aufgeteilt';

  @override
  String get spotifyClientIdHint =>
      'Eine Spotify-Client-ID besteht aus 32 Zeichen (0–9, a–f).';

  @override
  String get tidalClientIdHint =>
      'Die Client-ID findest du im Tidal-Developer-Portal unter deiner App (8–64 Zeichen).';

  @override
  String get browserLoginSuccess => 'Anmeldung erfolgreich';

  @override
  String get browserLoginClose =>
      'Du kannst dieses Fenster schließen und zu MusicHub zurückkehren.';
}
