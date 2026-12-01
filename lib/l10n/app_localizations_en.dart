// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'MusicHub';

  @override
  String get navLibrary => 'Library';

  @override
  String get navPlaylists => 'Playlists';

  @override
  String get navReview => 'Review';

  @override
  String get navSync => 'Sync';

  @override
  String get navStats => 'Statistics';

  @override
  String get navSettings => 'Settings';

  @override
  String updateAvailable(String version) {
    return 'MusicHub $version is available.';
  }

  @override
  String get updateLater => 'Later';

  @override
  String get updateDownload => 'Download';

  @override
  String get jobSpotifyImport => 'Spotify import';

  @override
  String get jobSpotifyExportImport => 'Spotify data export import';

  @override
  String get jobSpotifyHistoryImport => 'Spotify listening history import';

  @override
  String get jobTidalImport => 'Tidal import';

  @override
  String get jobLastfmImport => 'Last.fm import';

  @override
  String get jobLastfmDurations => 'Track lengths from Last.fm';

  @override
  String get jobMatchRun => 'Matching';

  @override
  String jobDone(String label) {
    return '$label finished';
  }

  @override
  String jobCancelled(String label) {
    return '$label cancelled';
  }

  @override
  String jobFailed(String label, String error) {
    return '$label failed: $error';
  }

  @override
  String get unknownError => 'unknown error';

  @override
  String get cancel => 'Cancel';

  @override
  String get undo => 'Undo';

  @override
  String get nothingToUndo => 'Nothing to undo';

  @override
  String undoneAction(String action) {
    return 'Undone: $action';
  }

  @override
  String get splitWhichVersion =>
      'Which version should become a separate song?';

  @override
  String splitDone(String title) {
    return '“$title” is now a separate song';
  }

  @override
  String get save => 'Save';

  @override
  String get nameLabel => 'Name';

  @override
  String addToPlaylistTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Add $count songs to playlist',
      one: 'Add to playlist',
    );
    return '$_temp0';
  }

  @override
  String get newPlaylistEllipsis => 'New playlist …';

  @override
  String songCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$_temp0';
  }

  @override
  String get newPlaylist => 'New playlist';

  @override
  String get create => 'Create';

  @override
  String addedToPlaylist(String name) {
    return 'Added to “$name”';
  }

  @override
  String get actions => 'Actions';

  @override
  String get addToPlaylistEllipsis => 'Add to playlist …';

  @override
  String get tagsEllipsis => 'Tags …';

  @override
  String listenIn(String service) {
    return 'Listen in $service';
  }

  @override
  String get splitEllipsis => 'Split …';

  @override
  String get removeFromPlaylist => 'Remove from playlist';

  @override
  String tagsChanged(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tags of $count songs changed',
      one: 'Tags changed',
    );
    return '$_temp0';
  }

  @override
  String get tagsUpdated => 'Tags updated';

  @override
  String tagsDialogTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tags for $count songs',
      one: 'Tags',
    );
    return '$_temp0';
  }

  @override
  String get newTag => 'New tag';

  @override
  String get createTag => 'Create tag';

  @override
  String get noTagsYet => 'No tags yet.';

  @override
  String get done => 'Done';

  @override
  String get manageTags => 'Manage tags';

  @override
  String get noTagsYetHint => 'No tags yet. Add them to a song via its ⋮ menu.';

  @override
  String get rename => 'Rename';

  @override
  String get renameTag => 'Rename tag';

  @override
  String get delete => 'Delete';

  @override
  String deleteTagTitle(String name) {
    return 'Delete tag “$name”?';
  }

  @override
  String get deleteTagText =>
      'The tag is removed from all songs. The songs themselves are kept.';

  @override
  String get close => 'Close';

  @override
  String mergedSong(String title) {
    return '“$title” merged';
  }

  @override
  String get songFallback => 'Song';

  @override
  String get markedNoDuplicates => 'Marked as “not duplicates”';

  @override
  String get searchingDuplicates => 'Looking for duplicate songs …';

  @override
  String get noDuplicatesFound => 'No duplicate songs found.';

  @override
  String duplicateHeader(int percent, String reason) {
    return '$percent % · $reason · Which song stays?';
  }

  @override
  String get notDuplicates => 'Not duplicates';

  @override
  String get merge => 'Merge';

  @override
  String playlistCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count playlists',
      one: '1 playlist',
    );
    return '$_temp0';
  }

  @override
  String get originSpotify => 'from Spotify';

  @override
  String get originSpotifyExport => 'from Spotify data export';

  @override
  String get originTidal => 'from Tidal';

  @override
  String get originOwn => 'Own';

  @override
  String get renamePlaylist => 'Rename playlist';

  @override
  String deleteNamedTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get deletePlaylistText =>
      'The playlist is deleted. The songs stay in your library.';

  @override
  String deletedNamed(String name) {
    return '“$name” deleted';
  }

  @override
  String get copyAsOwnPlaylist => 'Copy as own playlist';

  @override
  String get copy => 'Copy';

  @override
  String moveToFolderTitle(String name) {
    return 'Move “$name” to';
  }

  @override
  String get newFolderEllipsis => 'New folder …';

  @override
  String get noFolder => 'No folder (top level)';

  @override
  String get newFolder => 'New folder';

  @override
  String get renameFolder => 'Rename folder';

  @override
  String deleteFolderTitle(String name) {
    return 'Delete folder “$name”?';
  }

  @override
  String get deleteFolderText =>
      'The playlists inside are kept and move back to the top level.';

  @override
  String folderDeleted(String name) {
    return 'Folder “$name” deleted';
  }

  @override
  String get folderActions => 'Folder actions';

  @override
  String byOwner(String owner) {
    return 'by $owner';
  }

  @override
  String get playlistNotReadable =>
      'Contents not readable via the API – copy it into your own playlist in Spotify';

  @override
  String get playlistActions => 'Playlist actions';

  @override
  String get moveToFolderEllipsis => 'Move to folder …';

  @override
  String removedNamed(String name) {
    return '“$name” removed';
  }

  @override
  String get importedPlaylistHint =>
      'Imported playlist: it is replaced from the service on every import. Make your own copy to edit it.';

  @override
  String get playlistEmptyHint =>
      'Still empty. Add songs from the library via the ⋮ menu → “Add to playlist”.';

  @override
  String get noPlaylistsYet =>
      'No playlists yet. Create one or import them in the settings.';

  @override
  String get sortArtist => 'Artist';

  @override
  String get sortTitle => 'Title';

  @override
  String get sortAlbum => 'Album';

  @override
  String get sortDuration => 'Length';

  @override
  String get sortAdded => 'Added';

  @override
  String get filterByTag => 'Filter by tag';

  @override
  String get allSongs => 'All songs';

  @override
  String get manageTagsEllipsis => 'Manage tags …';

  @override
  String get tags => 'Tags';

  @override
  String get selectAll => 'Select all';

  @override
  String get selectAllMatches => 'Select all matches';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String get addToPlaylist => 'Add to playlist';

  @override
  String get clearSelection => 'Clear selection';

  @override
  String get libraryEmptyTitle => 'Your library is still empty';

  @override
  String get libraryEmptyHint =>
      'Connect Spotify or import your Spotify data export.';

  @override
  String get toSettings => 'Go to settings';

  @override
  String get librarySearchHint => 'Search title, artist or album';

  @override
  String get clearSearch => 'Clear search';

  @override
  String sortBy(String field) {
    return 'Sort: $field';
  }

  @override
  String get ascending => 'Ascending';

  @override
  String get descending => 'Descending';

  @override
  String songsOfTotal(int count, int total) {
    return '$count of $total songs';
  }

  @override
  String get matchAccepted => 'Match accepted';

  @override
  String get markedMissing => 'Marked as “not available there”';

  @override
  String get matchingTitle => 'Matching';

  @override
  String get nothingToReview => 'Nothing to review';

  @override
  String toReviewCount(int count) {
    return 'To review ($count)';
  }

  @override
  String get reviewEmptyHint =>
      'Uncertain matches show up here after a matching run.';

  @override
  String get duplicateSongs => 'Duplicate songs';

  @override
  String toService(String service) {
    return 'To $service';
  }

  @override
  String availableThere(int available, int total) {
    return '$available of $total songs available there';
  }

  @override
  String get noSongsInLibrary => 'No songs in the library yet.';

  @override
  String get allSongsMatched => 'All songs are matched.';

  @override
  String matchWith(String service) {
    return 'Match with $service';
  }

  @override
  String get localOnly => 'Local only';

  @override
  String get searchMissingAgain => 'Search unmatched again';

  @override
  String connectToSearch(String service) {
    return 'Connect $service in the settings first to search there. “Local only” compares with $service songs you have already imported.';
  }

  @override
  String fromService(String service) {
    return 'From $service';
  }

  @override
  String matchedConfirmed(int count) {
    return 'Matched ($count confirmed)';
  }

  @override
  String get matched => 'Matched';

  @override
  String get toReview => 'To review';

  @override
  String get notAvailableThere => 'Not available there';

  @override
  String get stillOpen => 'Pending';

  @override
  String searchedIn(String service) {
    return 'In your library → searched in $service';
  }

  @override
  String get accept => 'Accept';

  @override
  String get syncLog => 'Log';

  @override
  String get syncIntro => 'Keep your playlists up to date in other services.';

  @override
  String get favoriteSongs => 'Favorite songs';

  @override
  String transferFavorites(String service) {
    return 'Transfer favorite songs to $service';
  }

  @override
  String get lastAttemptFailed => 'Last attempt failed';

  @override
  String get neverTransferred => 'Never transferred';

  @override
  String lastSynced(String when) {
    return 'Last synced $when';
  }

  @override
  String get appendOnly => 'add only';

  @override
  String syncTo(String service) {
    return 'Sync to $service';
  }

  @override
  String get synchronize => 'Synchronize';

  @override
  String get noSyncTargetsTitle => 'No playlist is being transferred yet';

  @override
  String get noSyncTargetsHint =>
      'Open a playlist and choose “Transfer to service …”. It will then appear here.';

  @override
  String get toPlaylists => 'Go to playlists';

  @override
  String get notTransferredAnywhere => 'Not transferred to any service';

  @override
  String get transferToServiceEllipsis => 'Transfer to service …';

  @override
  String get neverTransferredLower => 'never transferred';

  @override
  String lastSyncedLower(String when) {
    return 'last synced $when';
  }

  @override
  String get syncTarget => 'Sync target';

  @override
  String get appendOnlyLong => 'Only add, never remove';

  @override
  String get removeSyncTarget => 'Remove sync target';

  @override
  String get removeSyncTargetTitle => 'Remove sync target?';

  @override
  String removeSyncTargetText(String service) {
    return 'The playlist in $service stays, but it will no longer be updated.';
  }

  @override
  String get remove => 'Remove';

  @override
  String get transferToService => 'Transfer to service';

  @override
  String serviceNotConnected(String service) {
    return '$service is not connected (settings).';
  }

  @override
  String createPlaylistIn(String service) {
    return 'Create new playlist in $service';
  }

  @override
  String linkWith(String name) {
    return 'Link with “$name”';
  }

  @override
  String overwrittenOnFirstSync(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$_temp0 · overwritten on first sync';
  }

  @override
  String get continueToPreview => 'Continue to preview';

  @override
  String loadingStateIn(String service) {
    return 'Loading current state in $service …';
  }

  @override
  String get starting => 'Starting …';

  @override
  String syncToTitle(String service) {
    return 'Sync to $service';
  }

  @override
  String errorWith(String error) {
    return 'Error: $error';
  }

  @override
  String get reload => 'Reload';

  @override
  String syncResult(int added, int removed, int moved) {
    return 'Done: $added added, $removed removed, $moved moved.';
  }

  @override
  String syncResultAdopted(
    int added,
    int removed,
    int moved,
    int adopted,
    String service,
  ) {
    return 'Done: $added added, $removed removed, $moved moved, $adopted change(s) taken over from $service.';
  }

  @override
  String get syncNotVerified =>
      'The service still differs. It will be compared again on the next sync.';

  @override
  String andMore(int count) {
    return '… and $count more';
  }

  @override
  String playlistWillBeCreated(String service) {
    return 'The playlist will be created in $service.';
  }

  @override
  String get allInSync => 'Everything in sync – nothing to do.';

  @override
  String diffAdd(int count) {
    return 'Add $count';
  }

  @override
  String diffRemove(int count) {
    return 'Remove $count';
  }

  @override
  String diffMove(int count) {
    return 'Reorder $count';
  }

  @override
  String diffExternal(int count, String service) {
    return '$count change(s) made directly in $service';
  }

  @override
  String importedChangesOverwritten(String service) {
    return 'Imported playlist: changes in $service will be overwritten.';
  }

  @override
  String get addedLower => 'added';

  @override
  String get removedLower => 'removed';

  @override
  String get discard => 'Discard';

  @override
  String notAvailableIn(int count, String service) {
    return '$count not available in $service';
  }

  @override
  String get notAvailableHint =>
      'Not matched or not playable there. You can match them in the review list.';

  @override
  String allowAdoptExisting(String service) {
    return 'The existing playlist in $service may be adjusted to match this one.';
  }

  @override
  String get backupBeforeSync => 'A backup is created automatically first.';

  @override
  String get syncLogTitle => 'Sync log';

  @override
  String get noSyncRuns => 'No sync runs yet.';

  @override
  String get allSongsTransferred => 'All songs transferred.';

  @override
  String get notTransferred => 'Not transferred:';

  @override
  String favoritesTo(String service) {
    return 'Favorite songs to $service';
  }

  @override
  String favoritesSaved(int count, String service) {
    return '$count favorite song(s) saved in $service.';
  }

  @override
  String favoritesAllSaved(String service) {
    return 'All matched favorite songs are already saved in $service.';
  }

  @override
  String favoritesToAdd(int count, String service) {
    return '$count favorite song(s) from other services will be saved in $service, oldest first. Nothing is removed.';
  }

  @override
  String favoritesUnresolved(int count, String service) {
    return '$count song(s) are not matched to $service yet (run matching first).';
  }

  @override
  String get transfer => 'Transfer';

  @override
  String get clientIdSaved => 'Client ID saved';

  @override
  String get connected => 'Connected';

  @override
  String connectedAs(String user) {
    return 'Connected as $user';
  }

  @override
  String likedInLibrary(int count) {
    return '$count favorite songs in the library';
  }

  @override
  String get notConnected => 'Not connected';

  @override
  String get notSetUp => 'Not set up yet';

  @override
  String get setupOnce => 'Setup (one-time)';

  @override
  String get enterRedirectUri => 'Enter this redirect URI:';

  @override
  String get redirectUriCopied => 'Redirect URI copied';

  @override
  String get pasteClientId => 'Paste the app’s client ID here:';

  @override
  String clientIdLabel(String service) {
    return '$service client ID';
  }

  @override
  String openDeveloperPortal(String service) {
    return 'Open $service developer portal';
  }

  @override
  String get loginFailed => 'Sign-in failed';

  @override
  String connectWith(String service) {
    return 'Connect with $service';
  }

  @override
  String importLibrary(String service) {
    return 'Import $service library';
  }

  @override
  String get disconnectFailed => 'Disconnecting failed';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get passwordTooShort => 'Please use at least 8 characters.';

  @override
  String get passwordsDiffer => 'The two passwords don’t match.';

  @override
  String get passwordWrong => 'The password is wrong.';

  @override
  String somethingFailed(String error) {
    return 'That didn’t work: $error';
  }

  @override
  String get forgotPassword => 'Forgot password?';

  @override
  String get forgotPasswordText =>
      'Then the saved sign-ins can no longer be opened. You can set a new password and sign in to Spotify, Tidal and Last.fm again. Your music library is kept.';

  @override
  String get resetSignIns => 'Reset sign-ins';

  @override
  String get unlockTitle => 'Unlock MusicHub';

  @override
  String get noKeyringTitle => 'No keyring found';

  @override
  String get unlockText =>
      'Your sign-ins for Spotify, Tidal and Last.fm are protected with a password.';

  @override
  String get noKeyringText =>
      'MusicHub normally stores sign-ins in the system keyring (GNOME Keyring or KWallet), which isn’t running here. You can encrypt the sign-ins with a password instead; MusicHub then asks for it on every start.';

  @override
  String get password => 'Password';

  @override
  String get repeatPassword => 'Repeat password';

  @override
  String get unlock => 'Unlock';

  @override
  String get setPassword => 'Set password';

  @override
  String get continueWithoutSaving =>
      'Continue without saving (sign-ins last until you quit)';

  @override
  String get keyringTip =>
      'Tip: with gnome-keyring (or KWallet) installed, MusicHub doesn’t need its own password.';

  @override
  String get lastfmEnterUser => 'Please enter your Last.fm username.';

  @override
  String get lastfmKeyFormat =>
      'A Last.fm API key has 32 characters (0–9, a–f).';

  @override
  String lastfmConnected(String user, int count) {
    return 'Last.fm connected: $user ($count scrobbles)';
  }

  @override
  String get lastfmDeleteTitle => 'Delete Last.fm data?';

  @override
  String get lastfmDeleteText =>
      'All scrobbles imported from Last.fm are removed from the statistics. Importing again brings them back.';

  @override
  String scrobblesDeleted(int count) {
    return '$count scrobbles deleted';
  }

  @override
  String connectedAsLower(String user) {
    return 'connected as $user';
  }

  @override
  String get notSetUpLower => 'not set up';

  @override
  String get lastfmIntro =>
      'For your Tidal listening history: Tidal scrobbles to Last.fm (in the Tidal app under Settings → connect Last.fm). MusicHub reads the scrobbles with your own API key.';

  @override
  String get lastfmKeyHowto =>
      'Create an API key: fill in the form at last.fm/api/account/create (name e.g. “MusicHub private”, leave the callback empty). Use the “API key” it shows.';

  @override
  String get createApiKey => 'Create API key';

  @override
  String get lastfmUser => 'Last.fm username';

  @override
  String get apiKey => 'API key';

  @override
  String get connect => 'Connect';

  @override
  String get nothingImported => 'Nothing imported yet.';

  @override
  String scrobblesImported(int count, String date) {
    return '$count scrobbles imported, newest from $date.';
  }

  @override
  String get importHistory => 'Import listening history';

  @override
  String get fetchNewScrobbles => 'Fetch new scrobbles';

  @override
  String get lastfmDeleteData => 'Delete Last.fm data';

  @override
  String get spotifyExportZip => 'Spotify data export (ZIP)';

  @override
  String backupCreated(String file) {
    return 'Backup created: $file';
  }

  @override
  String backupFailed(String error) {
    return 'Backup failed: $error';
  }

  @override
  String upToDate(String version) {
    return 'MusicHub is up to date (version $version).';
  }

  @override
  String versionAvailable(String version) {
    return 'Version $version is available';
  }

  @override
  String youHaveVersion(String version) {
    return 'You have version $version.';
  }

  @override
  String get textFile => 'Text file';

  @override
  String get errorReportSaved =>
      'Error report saved. You can now pass the file on.';

  @override
  String errorReportFailed(String error) {
    return 'Error report could not be saved: $error';
  }

  @override
  String get secretsSystem => 'System keyring';

  @override
  String get secretsPassword => 'encrypted with your password';

  @override
  String get secretsSession => 'only until you quit (not saved)';

  @override
  String get secretsLocked => 'locked';

  @override
  String get servicesSection => 'Services';

  @override
  String get tidalSetupSteps =>
      'Create an app in the Tidal developer portal and enable the scopes “user.read, collection.read/write, playlists.read/write, search.read”.';

  @override
  String get spotifySetupSteps =>
      'Create an app in the Spotify developer dashboard (select Web API).';

  @override
  String get spotifyPremiumNote =>
      'Note: Spotify requires the app owner to have Premium for their own developer apps. Without Premium: import the data export.';

  @override
  String get importDataExport => 'Import data export (ZIP)';

  @override
  String get importHistoryFile => 'Import listening history (ZIP/JSON)';

  @override
  String get languageSection => 'Language';

  @override
  String get language => 'Language';

  @override
  String get languageSystem => 'System language';

  @override
  String get dataSection => 'Data';

  @override
  String get createBackupNow => 'Create backup now';

  @override
  String get noBackupsYet => 'No backups yet';

  @override
  String backupsAvailable(int count) {
    return '$count backup(s) available';
  }

  @override
  String get database => 'Database';

  @override
  String schemaVersion(int version) {
    return 'Schema version $version';
  }

  @override
  String get dataFolder => 'Data folder';

  @override
  String get helpSection => 'Help & info';

  @override
  String get openSetupWizard => 'Open setup assistant';

  @override
  String get openSetupWizardHint => 'Connect services step by step';

  @override
  String get exportErrorReport => 'Export error report';

  @override
  String get exportErrorReportHint =>
      'Log without sign-in data, names or songs, to pass on if something goes wrong';

  @override
  String versionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get updateCheckOff => 'Update check is off in this build';

  @override
  String get checkForUpdates => 'Check for updates';

  @override
  String get signInsStored => 'Sign-ins stored';

  @override
  String get deviceId => 'Device ID';

  @override
  String get spotifyHistoryFiles => 'Spotify listening history (ZIP or JSON)';

  @override
  String get rangeLast4Weeks => 'last 4 weeks';

  @override
  String get rangeLast6Months => 'last 6 months';

  @override
  String get rangeLast12Months => 'last 12 months';

  @override
  String get rangeAllTime => 'all time';

  @override
  String get noneInLibrary =>
      'None of these songs are in the library – nothing to save.';

  @override
  String topSongsPlaylistName(String range) {
    return 'Top songs ($range)';
  }

  @override
  String playlistCreated(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return 'Playlist “$name” created with $_temp0.';
  }

  @override
  String playlistCreatedSkipped(String name, int count, int skipped) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return 'Playlist “$name” created with $_temp0 ($skipped skipped, not in the library).';
  }

  @override
  String get bucketDay => 'day';

  @override
  String get bucketWeek => 'week';

  @override
  String get bucketMonth => 'month';

  @override
  String get bucketYear => 'year';

  @override
  String minPlaySeconds(int seconds) {
    return 'Spotify play counts from $seconds s';
  }

  @override
  String get lastfmOnlyGapDays => 'Last.fm only for days without Spotify data';

  @override
  String get importSpotifyHistoryEllipsis =>
      'Import Spotify listening history …';

  @override
  String get preset4Weeks => '4 weeks';

  @override
  String get preset6Months => '6 months';

  @override
  String get preset12Months => '12 months';

  @override
  String get presetAll => 'All time';

  @override
  String get statPlays => 'Plays';

  @override
  String get statListeningTime => 'Listening time';

  @override
  String get statSongs => 'Songs';

  @override
  String get statArtists => 'Artists';

  @override
  String get statAlbums => 'Albums';

  @override
  String listeningTimePer(String bucket) {
    return 'Listening time per $bucket';
  }

  @override
  String get saveAsPlaylist => 'Save as playlist';

  @override
  String get noPlaysInRange => 'No plays in this period.';

  @override
  String get dataFromLastfm => 'Data from Last.fm';

  @override
  String get noHistoryYet => 'No listening history yet';

  @override
  String get noHistoryHint =>
      'Import your Spotify listening history (data export “Extended streaming history”, ZIP or the JSON files) or connect Last.fm for your Tidal history.';

  @override
  String get importSpotifyHistory => 'Import Spotify listening history';

  @override
  String get setUpLastfm => 'Set up Last.fm';

  @override
  String weekFrom(String date) {
    return 'Week of $date';
  }

  @override
  String playsCount(String count) {
    return '$count plays';
  }

  @override
  String get noData => 'No data';

  @override
  String get wizardTitle => 'Set up MusicHub';

  @override
  String get setUpLater => 'Set up later';

  @override
  String stepOf(int step, int total) {
    return 'Step $step of $total';
  }

  @override
  String get back => 'Back';

  @override
  String get letsGo => 'Let’s go';

  @override
  String get next => 'Next';

  @override
  String get welcomeTitle => 'Welcome to MusicHub';

  @override
  String get welcomeText =>
      'MusicHub brings your music from Spotify and Tidal into one place. There you can sort it, curate playlists and send them back to Tidal (later Spotify too). On top of that you get statistics on your listening history.';

  @override
  String get welcomeDevAppHint =>
      'Spotify and Tidal only let other programs in through your own “developer app”. You create it once on their websites; it’s free and takes about 5 minutes per service. The assistant shows you every step. Your data stays on this computer.';

  @override
  String get welcomeSkipHint =>
      'You can skip any step and do it later under “Settings”.';

  @override
  String get whichServices => 'Which services do you use?';

  @override
  String get chooseServices => 'Choose everything you want to set up.';

  @override
  String get optionTidal => 'Import your library and sync playlists to Tidal.';

  @override
  String get optionSpotifyApiTitle => 'Spotify (connection)';

  @override
  String get optionSpotifyApi =>
      'Load your library directly from Spotify. Needs a developer app: either your own (with Premium) or the client ID of someone who has added you.';

  @override
  String get optionSpotifyExportTitle => 'Spotify (data export)';

  @override
  String get optionSpotifyExport =>
      'Without Premium: read your library and listening history from Spotify’s data export.';

  @override
  String get optionLastfm =>
      'Listening history from Last.fm scrobbles, e.g. for Tidal. For statistics.';

  @override
  String get spotifyExportTitle => 'Spotify data export';

  @override
  String get spotifyExportIntro =>
      'Spotify gives you a copy of your data on request. That gets your favorite songs, playlists and listening history into MusicHub without a developer app and without Premium.';

  @override
  String get haveFilesAlready => 'Already have the files?';

  @override
  String get spotifyAccountDataZip => 'Spotify account data (ZIP)';

  @override
  String get importAccountData => 'Import account data (ZIP)';

  @override
  String get exportLaterHint =>
      'Otherwise: import later under Settings → Spotify once the email from Spotify has arrived.';

  @override
  String get lastfmWizardIntro =>
      'Tidal doesn’t hand out your listening history. If Tidal “scrobbles” to Last.fm (turn on Last.fm in the Tidal app under Settings), MusicHub gets the history from there.';

  @override
  String connectService(String service) {
    return 'Connect $service';
  }

  @override
  String get connectedContinue => 'Connected. Continue with “Next”.';

  @override
  String connectedAsContinue(String user) {
    return 'Connected as $user. Continue with “Next”.';
  }

  @override
  String get ownDevApp => 'Own developer app';

  @override
  String get getClientId => 'Get a client ID';

  @override
  String get reconnect => 'Reconnect';

  @override
  String get connectAndTest => 'Connect and test';

  @override
  String browserLoginOpened(String service) {
    return 'The $service sign-in has opened in your browser. Sign in and allow access. MusicHub continues here automatically afterwards.';
  }

  @override
  String get browserErrorQuestion => 'Error message in the browser?';

  @override
  String get importLastfmHistory => 'Import Last.fm listening history';

  @override
  String get almostDone => 'Almost done';

  @override
  String get connectedLower => 'connected';

  @override
  String get setUpDoneLower => 'set up';

  @override
  String get firstImport => 'First import';

  @override
  String get importRunsInBackground =>
      'The import runs in the background; you can see the progress at the bottom of the window.';

  @override
  String get afterImportHint =>
      'After the import: start matching in the “Review” section. Then MusicHub knows which Spotify song belongs to which Tidal song and can transfer playlists.';

  @override
  String get copied => 'Copied';

  @override
  String openSite(String site) {
    return 'Open $site';
  }

  @override
  String get tidalStep1 =>
      'Open the Tidal developer portal and sign in with your Tidal account.';

  @override
  String get tidalStep2 =>
      'Create a new app (“Create new app”). The name doesn’t matter, e.g. “MusicHub”.';

  @override
  String get tidalStep3 =>
      'In the app’s settings, enter this redirect URI and save:';

  @override
  String get tidalStep4 =>
      'Enable the permissions (scopes): user.read, collection.read, collection.write, playlists.read, playlists.write and search.read.';

  @override
  String get tidalStep5 => 'Copy the app’s “Client ID” and paste it below.';

  @override
  String get spotifyStep1 =>
      'Open the Spotify developer dashboard and sign in with your Spotify account. Spotify requires a Premium subscription for this.';

  @override
  String get spotifyStep2 =>
      'Click “Create app”. Name and description don’t matter, e.g. “MusicHub”.';

  @override
  String get spotifyStep3 =>
      'Under “Redirect URIs”, enter exactly this address and click “Add”:';

  @override
  String get spotifyStep4 =>
      'Under “Which API/SDKs”, tick “Web API”, accept the terms and click “Save”.';

  @override
  String get spotifyStep5 =>
      'Open the app, then “Settings”, copy the “Client ID” and paste it below.';

  @override
  String get spotifySharedStep1 =>
      'Someone with Spotify Premium has a developer app and gives you the client ID. Give that person the email address of your Spotify account.';

  @override
  String get spotifySharedStep2 =>
      'That person adds you in the Spotify developer dashboard under “User Management” (up to 5 people per app).';

  @override
  String get spotifySharedStep3 =>
      'Paste the client ID below and connect with your own Spotify account.';

  @override
  String get spotifyExportStep1 =>
      'Open your account’s privacy settings on spotify.com.';

  @override
  String get openPrivacySettings => 'Open privacy settings';

  @override
  String get spotifyExportStep2 =>
      'Under “Download your data”, request “Account data” (library and playlists, arrives within a few days) and “Extended streaming history” (listening history, can take up to 30 days).';

  @override
  String get spotifyExportStep3 =>
      'Confirm the email from Spotify. Once the data is ready, another email arrives with the download (ZIP file).';

  @override
  String get lastfmStep1 =>
      'Create a free API key with your Last.fm account. Leave “Callback URL” empty.';

  @override
  String get lastfmStep2 =>
      'Enter your Last.fm username and the API key below and click “Connect”.';

  @override
  String get troubleRedirect =>
      'The redirect URI in the dashboard doesn’t match exactly. Copy it with the button above, enter it, click “Add” and then “Save” at the bottom.';

  @override
  String get troubleClient =>
      'The client ID is wrong. Copy it again from “Settings”.';

  @override
  String get troubleNotRegistered =>
      'Your Spotify account is missing under “User Management” of the developer app. The app owner has to add you with your Spotify account’s email address.';

  @override
  String playlistToService(String name, String service) {
    return '“$name” → $service';
  }

  @override
  String get errServiceGeneric => 'The service';

  @override
  String get errLoginCancelled => 'Sign-in cancelled.';

  @override
  String get errAccessDenied =>
      'You declined access in the browser. Start the sign-in again and click “Agree” there.';

  @override
  String errNotConnected(String service) {
    return '$service is not connected. Please sign in first.';
  }

  @override
  String get errInvalidClient =>
      'The client ID is not recognized. Copy it again from the developer portal (without spaces).';

  @override
  String get errRedirect =>
      'The redirect URI doesn’t match. Enter it in the developer portal exactly as MusicHub shows it and save the app settings there.';

  @override
  String get errInvalidGrant =>
      'The sign-in has expired or was revoked. Please connect again.';

  @override
  String get errLoginTimeout =>
      'No response came back from the browser. Usually the redirect URI or the client ID is wrong. Check the browser window for an error message.';

  @override
  String get errState =>
      'The sign-in came from an outdated browser window. Close it and start the sign-in again.';

  @override
  String errSignInAgain(String service) {
    return '$service: please sign in again.';
  }

  @override
  String errLoginFailed(String details) {
    return 'Sign-in failed: $details';
  }

  @override
  String err401(String service) {
    return '$service did not accept the sign-in. Please disconnect and reconnect in the settings.';
  }

  @override
  String get err403Spotify =>
      'Spotify denies access. Your Spotify account must be listed under “User Management” in the developer app, and the app owner needs Spotify Premium.';

  @override
  String err403(String service) {
    return '$service denies access. Check in the developer portal that all required permissions (scopes) are enabled, then connect again.';
  }

  @override
  String err404(String service) {
    return '$service doesn’t know the requested item (anymore).';
  }

  @override
  String err429(String service) {
    return '$service reports too many requests. Please try again in a few minutes.';
  }

  @override
  String err5xx(String service) {
    return '$service is having problems right now. Please try again later.';
  }

  @override
  String errHttp(String service, int status) {
    return '$service responded with an error (HTTP $status).';
  }

  @override
  String get errPortInUse =>
      'The sign-in port is in use. Is MusicHub running twice, or is a sign-in still running in the background? Wait a moment or restart MusicHub.';

  @override
  String get errOffline =>
      'No connection to the internet or the service. Check your internet connection.';

  @override
  String get errTls =>
      'The secure connection failed. Are the computer’s date and time correct?';

  @override
  String errTimeout(String service) {
    return '$service is not responding. Please try again later.';
  }

  @override
  String errHttpException(String details) {
    return 'No connection to the service: $details';
  }

  @override
  String errUnexpected(String details) {
    return 'Unexpected error: $details';
  }

  @override
  String get lastfmErrKey => 'The API key is invalid or suspended.';

  @override
  String get lastfmErrUser => 'This Last.fm user doesn’t exist.';

  @override
  String get lastfmErrHidden =>
      'The Last.fm profile hides its listening history. In Last.fm, turn off “Hide recent listening information” under Settings → Privacy and try again.';

  @override
  String get lastfmErrRate =>
      'Last.fm is throttling right now (too many requests). Please try again later.';

  @override
  String lastfmErrOther(String message) {
    return 'Last.fm reports: $message';
  }

  @override
  String get exportNoPath => 'No file path given';

  @override
  String get exportReading => 'Reading data export …';

  @override
  String get exportNoLibrary =>
      'No library data found. Expected is the “Account data” export (contains YourLibrary.json and Playlist*.json).';

  @override
  String progressFavorites(int done, int total) {
    return 'Favorite songs: $done of $total';
  }

  @override
  String progressPlaylist(String name) {
    return 'Playlist: $name';
  }

  @override
  String get exportDone => 'Data export imported';

  @override
  String get exportBadZip => 'The file is not a valid ZIP archive or is empty.';

  @override
  String get historyNoFile => 'No file given';

  @override
  String get historyReading => 'Reading listening history …';

  @override
  String get historyNotFound =>
      'No listening history found. Expected are files like “Streaming_History_Audio_….json”, “endsong_….json” or “StreamingHistory….json”.';

  @override
  String progressPlays(int done, int total) {
    return 'Plays: $done of $total';
  }

  @override
  String get progressLinking => 'Linking songs …';

  @override
  String get historyDone => 'Listening history imported';

  @override
  String get historyBadZip => 'The file is not a valid ZIP archive.';

  @override
  String historyBadJson(String name) {
    return '$name is not a valid JSON file.';
  }

  @override
  String get progressSavedAlbums => 'Saved albums …';

  @override
  String get progressFollowedArtists => 'Followed artists …';

  @override
  String get progressListingPlaylists => 'Listing playlists …';

  @override
  String progressPlaylistOf(int index, int total, String name) {
    return 'Playlist $index/$total: $name';
  }

  @override
  String get progressTidalFavorites => 'Reading Tidal favorites …';

  @override
  String get progressFavoriteAlbums => 'Favorite albums …';

  @override
  String get progressFavoriteArtists => 'Favorite artists …';

  @override
  String progressNewSongs(String label, int done, int total) {
    return '$label: $done of $total new songs';
  }

  @override
  String get progressFavoriteSongs => 'Favorite songs';

  @override
  String get progressLastfmAll => 'Last.fm: loading full history …';

  @override
  String get progressLastfmNew => 'Last.fm: new scrobbles …';

  @override
  String progressLastfmPage(int page, int total, int added) {
    return 'Last.fm: page $page of $total ($added new)';
  }

  @override
  String get lastfmImported => 'Last.fm imported';

  @override
  String progressDurations(int done, int total) {
    return 'Track lengths from Last.fm: $done of $total';
  }

  @override
  String get durationsLoaded => 'Track lengths loaded';

  @override
  String progressMatchPrepare(String service) {
    return 'Preparing matching with $service …';
  }

  @override
  String progressMatch(String service, int done, int total) {
    return 'Matching with $service: $done / $total';
  }

  @override
  String get progressComparing => 'Comparing …';

  @override
  String progressCreatingPlaylist(String service) {
    return 'Creating playlist in $service …';
  }

  @override
  String progressTransferring(int step, int total) {
    return 'Transferring ($step/$total) …';
  }

  @override
  String get progressVerifying => 'Checking result …';

  @override
  String get syncLogCreated => 'Playlist created';

  @override
  String syncLogMoved(int count) {
    return '$count moved';
  }

  @override
  String syncLogAdopted(int count) {
    return '$count external change(s) taken over';
  }

  @override
  String get syncLogNotVerified =>
      'The service differs from the expected state – it will be compared again on the next sync';

  @override
  String undoAdoptedFrom(String service) {
    return 'Changes from $service taken over';
  }

  @override
  String undoPlaylistCreated(String name) {
    return 'Playlist “$name” created';
  }

  @override
  String get undoPlaylistRenamed => 'Playlist renamed';

  @override
  String get undoPlaylistDeleted => 'Playlist deleted';

  @override
  String get undoPlaylistCopied => 'Playlist copied';

  @override
  String undoSongsAdded(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs added',
      one: 'Song added',
    );
    return '$_temp0';
  }

  @override
  String undoSongsRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs removed',
      one: 'Song removed',
    );
    return '$_temp0';
  }

  @override
  String get undoSongMoved => 'Song moved';

  @override
  String undoFolderCreated(String name) {
    return 'Folder “$name” created';
  }

  @override
  String get undoFolderRenamed => 'Folder renamed';

  @override
  String get undoFolderDeleted => 'Folder deleted';

  @override
  String get undoPlaylistMoved => 'Playlist moved';

  @override
  String undoTagCreated(String name) {
    return 'Tag “$name” created';
  }

  @override
  String get undoTagRenamed => 'Tag renamed';

  @override
  String get undoTagDeleted => 'Tag deleted';

  @override
  String undoTagAssigned(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tag added to $count songs',
      one: 'Tag added',
    );
    return '$_temp0';
  }

  @override
  String undoTagRemoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tag removed from $count songs',
      one: 'Tag removed',
    );
    return '$_temp0';
  }

  @override
  String get dupReasonMatch => 'matched during matching';

  @override
  String get dupReasonIsrc => 'same ISRC';

  @override
  String get dupReasonTitleArtist => 'same title and artist';

  @override
  String get undoSongsMerged => 'Songs merged';

  @override
  String get undoSongSplit => 'Song split';

  @override
  String get spotifyClientIdHint =>
      'A Spotify client ID has 32 characters (0–9, a–f).';

  @override
  String get tidalClientIdHint =>
      'You can find the client ID in the Tidal developer portal under your app (8–64 characters).';

  @override
  String get browserLoginSuccess => 'Signed in successfully';

  @override
  String get browserLoginClose =>
      'You can close this window and return to MusicHub.';
}
