import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_de.dart';
import 'app_localizations_en.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('de'),
    Locale('en'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In de, this message translates to:
  /// **'MusicHub'**
  String get appTitle;

  /// No description provided for @navLibrary.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek'**
  String get navLibrary;

  /// No description provided for @navPlaylists.
  ///
  /// In de, this message translates to:
  /// **'Playlists'**
  String get navPlaylists;

  /// No description provided for @navReview.
  ///
  /// In de, this message translates to:
  /// **'Prüfliste'**
  String get navReview;

  /// No description provided for @navSync.
  ///
  /// In de, this message translates to:
  /// **'Sync'**
  String get navSync;

  /// No description provided for @navStats.
  ///
  /// In de, this message translates to:
  /// **'Statistiken'**
  String get navStats;

  /// No description provided for @navSettings.
  ///
  /// In de, this message translates to:
  /// **'Einstellungen'**
  String get navSettings;

  /// No description provided for @updateAvailable.
  ///
  /// In de, this message translates to:
  /// **'MusicHub {version} ist verfügbar.'**
  String updateAvailable(String version);

  /// No description provided for @updateLater.
  ///
  /// In de, this message translates to:
  /// **'Später'**
  String get updateLater;

  /// No description provided for @updateDownload.
  ///
  /// In de, this message translates to:
  /// **'Herunterladen'**
  String get updateDownload;

  /// No description provided for @jobSpotifyImport.
  ///
  /// In de, this message translates to:
  /// **'Spotify-Import'**
  String get jobSpotifyImport;

  /// No description provided for @jobSpotifyExportImport.
  ///
  /// In de, this message translates to:
  /// **'Import Spotify-Datenexport'**
  String get jobSpotifyExportImport;

  /// No description provided for @jobSpotifyHistoryImport.
  ///
  /// In de, this message translates to:
  /// **'Import Spotify-Hörhistorie'**
  String get jobSpotifyHistoryImport;

  /// No description provided for @jobTidalImport.
  ///
  /// In de, this message translates to:
  /// **'Tidal-Import'**
  String get jobTidalImport;

  /// No description provided for @jobLastfmImport.
  ///
  /// In de, this message translates to:
  /// **'Last.fm-Import'**
  String get jobLastfmImport;

  /// No description provided for @jobLastfmDurations.
  ///
  /// In de, this message translates to:
  /// **'Songlängen von Last.fm'**
  String get jobLastfmDurations;

  /// No description provided for @jobMatchRun.
  ///
  /// In de, this message translates to:
  /// **'Abgleich'**
  String get jobMatchRun;

  /// No description provided for @jobDone.
  ///
  /// In de, this message translates to:
  /// **'{label} abgeschlossen'**
  String jobDone(String label);

  /// No description provided for @jobCancelled.
  ///
  /// In de, this message translates to:
  /// **'{label} abgebrochen'**
  String jobCancelled(String label);

  /// No description provided for @jobFailed.
  ///
  /// In de, this message translates to:
  /// **'{label} fehlgeschlagen: {error}'**
  String jobFailed(String label, String error);

  /// No description provided for @unknownError.
  ///
  /// In de, this message translates to:
  /// **'unbekannter Fehler'**
  String get unknownError;

  /// No description provided for @cancel.
  ///
  /// In de, this message translates to:
  /// **'Abbrechen'**
  String get cancel;

  /// No description provided for @undo.
  ///
  /// In de, this message translates to:
  /// **'Rückgängig'**
  String get undo;

  /// No description provided for @nothingToUndo.
  ///
  /// In de, this message translates to:
  /// **'Nichts rückgängig zu machen'**
  String get nothingToUndo;

  /// No description provided for @undoneAction.
  ///
  /// In de, this message translates to:
  /// **'Rückgängig: {action}'**
  String undoneAction(String action);

  /// No description provided for @splitWhichVersion.
  ///
  /// In de, this message translates to:
  /// **'Welche Fassung soll ein eigener Song werden?'**
  String get splitWhichVersion;

  /// No description provided for @splitDone.
  ///
  /// In de, this message translates to:
  /// **'„{title}“ ist jetzt ein eigener Song'**
  String splitDone(String title);

  /// No description provided for @save.
  ///
  /// In de, this message translates to:
  /// **'Speichern'**
  String get save;

  /// No description provided for @nameLabel.
  ///
  /// In de, this message translates to:
  /// **'Name'**
  String get nameLabel;

  /// No description provided for @addToPlaylistTitle.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Zu Playlist hinzufügen} other{{count} Songs zu Playlist hinzufügen}}'**
  String addToPlaylistTitle(int count);

  /// No description provided for @newPlaylistEllipsis.
  ///
  /// In de, this message translates to:
  /// **'Neue Playlist …'**
  String get newPlaylistEllipsis;

  /// No description provided for @songCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Song} other{{count} Songs}}'**
  String songCount(int count);

  /// No description provided for @newPlaylist.
  ///
  /// In de, this message translates to:
  /// **'Neue Playlist'**
  String get newPlaylist;

  /// No description provided for @create.
  ///
  /// In de, this message translates to:
  /// **'Anlegen'**
  String get create;

  /// No description provided for @addedToPlaylist.
  ///
  /// In de, this message translates to:
  /// **'Zu „{name}“ hinzugefügt'**
  String addedToPlaylist(String name);

  /// No description provided for @actions.
  ///
  /// In de, this message translates to:
  /// **'Aktionen'**
  String get actions;

  /// No description provided for @addToPlaylistEllipsis.
  ///
  /// In de, this message translates to:
  /// **'Zu Playlist hinzufügen …'**
  String get addToPlaylistEllipsis;

  /// No description provided for @tagsEllipsis.
  ///
  /// In de, this message translates to:
  /// **'Tags …'**
  String get tagsEllipsis;

  /// No description provided for @listenIn.
  ///
  /// In de, this message translates to:
  /// **'In {service} anhören'**
  String listenIn(String service);

  /// No description provided for @splitEllipsis.
  ///
  /// In de, this message translates to:
  /// **'Aufteilen …'**
  String get splitEllipsis;

  /// No description provided for @removeFromPlaylist.
  ///
  /// In de, this message translates to:
  /// **'Aus Playlist entfernen'**
  String get removeFromPlaylist;

  /// No description provided for @tagsChanged.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Tags geändert} other{Tags von {count} Songs geändert}}'**
  String tagsChanged(int count);

  /// No description provided for @tagsUpdated.
  ///
  /// In de, this message translates to:
  /// **'Tags aktualisiert'**
  String get tagsUpdated;

  /// No description provided for @tagsDialogTitle.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Tags} other{Tags für {count} Songs}}'**
  String tagsDialogTitle(int count);

  /// No description provided for @newTag.
  ///
  /// In de, this message translates to:
  /// **'Neuer Tag'**
  String get newTag;

  /// No description provided for @createTag.
  ///
  /// In de, this message translates to:
  /// **'Tag anlegen'**
  String get createTag;

  /// No description provided for @noTagsYet.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Tags.'**
  String get noTagsYet;

  /// No description provided for @done.
  ///
  /// In de, this message translates to:
  /// **'Fertig'**
  String get done;

  /// No description provided for @manageTags.
  ///
  /// In de, this message translates to:
  /// **'Tags verwalten'**
  String get manageTags;

  /// No description provided for @noTagsYetHint.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Tags. Vergib sie über das Menü ⋮ an einem Song.'**
  String get noTagsYetHint;

  /// No description provided for @rename.
  ///
  /// In de, this message translates to:
  /// **'Umbenennen'**
  String get rename;

  /// No description provided for @renameTag.
  ///
  /// In de, this message translates to:
  /// **'Tag umbenennen'**
  String get renameTag;

  /// No description provided for @delete.
  ///
  /// In de, this message translates to:
  /// **'Löschen'**
  String get delete;

  /// No description provided for @deleteTagTitle.
  ///
  /// In de, this message translates to:
  /// **'Tag „{name}“ löschen?'**
  String deleteTagTitle(String name);

  /// No description provided for @deleteTagText.
  ///
  /// In de, this message translates to:
  /// **'Der Tag wird von allen Songs entfernt. Die Songs bleiben erhalten.'**
  String get deleteTagText;

  /// No description provided for @close.
  ///
  /// In de, this message translates to:
  /// **'Schließen'**
  String get close;

  /// No description provided for @mergedSong.
  ///
  /// In de, this message translates to:
  /// **'„{title}“ zusammengeführt'**
  String mergedSong(String title);

  /// No description provided for @songFallback.
  ///
  /// In de, this message translates to:
  /// **'Song'**
  String get songFallback;

  /// No description provided for @markedNoDuplicates.
  ///
  /// In de, this message translates to:
  /// **'Als „keine Duplikate“ markiert'**
  String get markedNoDuplicates;

  /// No description provided for @searchingDuplicates.
  ///
  /// In de, this message translates to:
  /// **'Suche doppelte Songs …'**
  String get searchingDuplicates;

  /// No description provided for @noDuplicatesFound.
  ///
  /// In de, this message translates to:
  /// **'Keine doppelten Songs gefunden.'**
  String get noDuplicatesFound;

  /// No description provided for @duplicateHeader.
  ///
  /// In de, this message translates to:
  /// **'{percent} % · {reason} · Welcher Song bleibt?'**
  String duplicateHeader(int percent, String reason);

  /// No description provided for @notDuplicates.
  ///
  /// In de, this message translates to:
  /// **'Keine Duplikate'**
  String get notDuplicates;

  /// No description provided for @merge.
  ///
  /// In de, this message translates to:
  /// **'Zusammenführen'**
  String get merge;

  /// No description provided for @playlistCount.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Playlist} other{{count} Playlists}}'**
  String playlistCount(int count);

  /// No description provided for @originSpotify.
  ///
  /// In de, this message translates to:
  /// **'aus Spotify'**
  String get originSpotify;

  /// No description provided for @originSpotifyExport.
  ///
  /// In de, this message translates to:
  /// **'aus Spotify-Datenexport'**
  String get originSpotifyExport;

  /// No description provided for @originTidal.
  ///
  /// In de, this message translates to:
  /// **'aus Tidal'**
  String get originTidal;

  /// No description provided for @originOwn.
  ///
  /// In de, this message translates to:
  /// **'Eigene'**
  String get originOwn;

  /// No description provided for @renamePlaylist.
  ///
  /// In de, this message translates to:
  /// **'Playlist umbenennen'**
  String get renamePlaylist;

  /// No description provided for @deleteNamedTitle.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ löschen?'**
  String deleteNamedTitle(String name);

  /// No description provided for @deletePlaylistText.
  ///
  /// In de, this message translates to:
  /// **'Die Playlist wird gelöscht. Die Songs bleiben in deiner Bibliothek.'**
  String get deletePlaylistText;

  /// No description provided for @deletedNamed.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ gelöscht'**
  String deletedNamed(String name);

  /// No description provided for @copyAsOwnPlaylist.
  ///
  /// In de, this message translates to:
  /// **'Als eigene Playlist kopieren'**
  String get copyAsOwnPlaylist;

  /// No description provided for @copy.
  ///
  /// In de, this message translates to:
  /// **'Kopieren'**
  String get copy;

  /// No description provided for @moveToFolderTitle.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ verschieben nach'**
  String moveToFolderTitle(String name);

  /// No description provided for @newFolderEllipsis.
  ///
  /// In de, this message translates to:
  /// **'Neuer Ordner …'**
  String get newFolderEllipsis;

  /// No description provided for @noFolder.
  ///
  /// In de, this message translates to:
  /// **'Kein Ordner (oberste Ebene)'**
  String get noFolder;

  /// No description provided for @newFolder.
  ///
  /// In de, this message translates to:
  /// **'Neuer Ordner'**
  String get newFolder;

  /// No description provided for @renameFolder.
  ///
  /// In de, this message translates to:
  /// **'Ordner umbenennen'**
  String get renameFolder;

  /// No description provided for @deleteFolderTitle.
  ///
  /// In de, this message translates to:
  /// **'Ordner „{name}“ löschen?'**
  String deleteFolderTitle(String name);

  /// No description provided for @deleteFolderText.
  ///
  /// In de, this message translates to:
  /// **'Die Playlists darin bleiben erhalten und stehen danach wieder auf oberster Ebene.'**
  String get deleteFolderText;

  /// No description provided for @folderDeleted.
  ///
  /// In de, this message translates to:
  /// **'Ordner „{name}“ gelöscht'**
  String folderDeleted(String name);

  /// No description provided for @folderActions.
  ///
  /// In de, this message translates to:
  /// **'Ordner-Aktionen'**
  String get folderActions;

  /// No description provided for @byOwner.
  ///
  /// In de, this message translates to:
  /// **'von {owner}'**
  String byOwner(String owner);

  /// No description provided for @playlistNotReadable.
  ///
  /// In de, this message translates to:
  /// **'Inhalte per API nicht lesbar – in Spotify in eine eigene Playlist kopieren'**
  String get playlistNotReadable;

  /// No description provided for @playlistActions.
  ///
  /// In de, this message translates to:
  /// **'Playlist-Aktionen'**
  String get playlistActions;

  /// No description provided for @moveToFolderEllipsis.
  ///
  /// In de, this message translates to:
  /// **'In Ordner verschieben …'**
  String get moveToFolderEllipsis;

  /// No description provided for @removedNamed.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ entfernt'**
  String removedNamed(String name);

  /// No description provided for @importedPlaylistHint.
  ///
  /// In de, this message translates to:
  /// **'Importierte Playlist: wird bei jedem Import aus dem Dienst übernommen. Zum Bearbeiten eine eigene Kopie anlegen.'**
  String get importedPlaylistHint;

  /// No description provided for @playlistEmptyHint.
  ///
  /// In de, this message translates to:
  /// **'Noch leer. Füge Songs in der Bibliothek über das Menü ⋮ → „Zu Playlist hinzufügen“ hinzu.'**
  String get playlistEmptyHint;

  /// No description provided for @noPlaylistsYet.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Playlists. Lege eine an oder importiere sie über die Einstellungen.'**
  String get noPlaylistsYet;

  /// No description provided for @sortArtist.
  ///
  /// In de, this message translates to:
  /// **'Künstler'**
  String get sortArtist;

  /// No description provided for @sortTitle.
  ///
  /// In de, this message translates to:
  /// **'Titel'**
  String get sortTitle;

  /// No description provided for @sortAlbum.
  ///
  /// In de, this message translates to:
  /// **'Album'**
  String get sortAlbum;

  /// No description provided for @sortDuration.
  ///
  /// In de, this message translates to:
  /// **'Dauer'**
  String get sortDuration;

  /// No description provided for @sortAdded.
  ///
  /// In de, this message translates to:
  /// **'Hinzugefügt'**
  String get sortAdded;

  /// No description provided for @filterByTag.
  ///
  /// In de, this message translates to:
  /// **'Nach Tag filtern'**
  String get filterByTag;

  /// No description provided for @allSongs.
  ///
  /// In de, this message translates to:
  /// **'Alle Songs'**
  String get allSongs;

  /// No description provided for @manageTagsEllipsis.
  ///
  /// In de, this message translates to:
  /// **'Tags verwalten …'**
  String get manageTagsEllipsis;

  /// No description provided for @tags.
  ///
  /// In de, this message translates to:
  /// **'Tags'**
  String get tags;

  /// No description provided for @selectAll.
  ///
  /// In de, this message translates to:
  /// **'Alle auswählen'**
  String get selectAll;

  /// No description provided for @selectAllMatches.
  ///
  /// In de, this message translates to:
  /// **'Alle Treffer auswählen'**
  String get selectAllMatches;

  /// No description provided for @selectedCount.
  ///
  /// In de, this message translates to:
  /// **'{count} ausgewählt'**
  String selectedCount(int count);

  /// No description provided for @addToPlaylist.
  ///
  /// In de, this message translates to:
  /// **'Zu Playlist hinzufügen'**
  String get addToPlaylist;

  /// No description provided for @clearSelection.
  ///
  /// In de, this message translates to:
  /// **'Auswahl aufheben'**
  String get clearSelection;

  /// No description provided for @libraryEmptyTitle.
  ///
  /// In de, this message translates to:
  /// **'Deine Bibliothek ist noch leer'**
  String get libraryEmptyTitle;

  /// No description provided for @libraryEmptyHint.
  ///
  /// In de, this message translates to:
  /// **'Verbinde Spotify oder importiere deinen Spotify-Datenexport.'**
  String get libraryEmptyHint;

  /// No description provided for @toSettings.
  ///
  /// In de, this message translates to:
  /// **'Zu den Einstellungen'**
  String get toSettings;

  /// No description provided for @librarySearchHint.
  ///
  /// In de, this message translates to:
  /// **'Titel, Künstler oder Album suchen'**
  String get librarySearchHint;

  /// No description provided for @clearSearch.
  ///
  /// In de, this message translates to:
  /// **'Suche leeren'**
  String get clearSearch;

  /// No description provided for @sortBy.
  ///
  /// In de, this message translates to:
  /// **'Sortieren: {field}'**
  String sortBy(String field);

  /// No description provided for @ascending.
  ///
  /// In de, this message translates to:
  /// **'Aufsteigend'**
  String get ascending;

  /// No description provided for @descending.
  ///
  /// In de, this message translates to:
  /// **'Absteigend'**
  String get descending;

  /// No description provided for @songsOfTotal.
  ///
  /// In de, this message translates to:
  /// **'{count} von {total} Songs'**
  String songsOfTotal(int count, int total);

  /// No description provided for @matchAccepted.
  ///
  /// In de, this message translates to:
  /// **'Zuordnung übernommen'**
  String get matchAccepted;

  /// No description provided for @markedMissing.
  ///
  /// In de, this message translates to:
  /// **'Als „gibt es dort nicht“ markiert'**
  String get markedMissing;

  /// No description provided for @matchingTitle.
  ///
  /// In de, this message translates to:
  /// **'Abgleich'**
  String get matchingTitle;

  /// No description provided for @nothingToReview.
  ///
  /// In de, this message translates to:
  /// **'Nichts zu prüfen'**
  String get nothingToReview;

  /// No description provided for @toReviewCount.
  ///
  /// In de, this message translates to:
  /// **'Zu prüfen ({count})'**
  String toReviewCount(int count);

  /// No description provided for @reviewEmptyHint.
  ///
  /// In de, this message translates to:
  /// **'Unsichere Zuordnungen erscheinen hier, nachdem ein Abgleich gelaufen ist.'**
  String get reviewEmptyHint;

  /// No description provided for @duplicateSongs.
  ///
  /// In de, this message translates to:
  /// **'Doppelte Songs'**
  String get duplicateSongs;

  /// No description provided for @toService.
  ///
  /// In de, this message translates to:
  /// **'Nach {service}'**
  String toService(String service);

  /// No description provided for @availableThere.
  ///
  /// In de, this message translates to:
  /// **'{available} von {total} Songs dort verfügbar'**
  String availableThere(int available, int total);

  /// No description provided for @noSongsInLibrary.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Songs in der Bibliothek.'**
  String get noSongsInLibrary;

  /// No description provided for @allSongsMatched.
  ///
  /// In de, this message translates to:
  /// **'Alle Songs sind abgeglichen.'**
  String get allSongsMatched;

  /// No description provided for @matchWith.
  ///
  /// In de, this message translates to:
  /// **'Mit {service} abgleichen'**
  String matchWith(String service);

  /// No description provided for @localOnly.
  ///
  /// In de, this message translates to:
  /// **'Nur lokal'**
  String get localOnly;

  /// No description provided for @searchMissingAgain.
  ///
  /// In de, this message translates to:
  /// **'Nicht Gefundenes erneut suchen'**
  String get searchMissingAgain;

  /// No description provided for @connectToSearch.
  ///
  /// In de, this message translates to:
  /// **'Für die Suche in {service} erst in den Einstellungen verbinden. „Nur lokal“ vergleicht mit bereits importierten {service}-Songs.'**
  String connectToSearch(String service);

  /// No description provided for @fromService.
  ///
  /// In de, this message translates to:
  /// **'Aus {service}'**
  String fromService(String service);

  /// No description provided for @matchedConfirmed.
  ///
  /// In de, this message translates to:
  /// **'Zugeordnet ({count} bestätigt)'**
  String matchedConfirmed(int count);

  /// No description provided for @matched.
  ///
  /// In de, this message translates to:
  /// **'Zugeordnet'**
  String get matched;

  /// No description provided for @toReview.
  ///
  /// In de, this message translates to:
  /// **'Zu prüfen'**
  String get toReview;

  /// No description provided for @notAvailableThere.
  ///
  /// In de, this message translates to:
  /// **'Gibt es dort nicht'**
  String get notAvailableThere;

  /// No description provided for @stillOpen.
  ///
  /// In de, this message translates to:
  /// **'Noch offen'**
  String get stillOpen;

  /// No description provided for @searchedIn.
  ///
  /// In de, this message translates to:
  /// **'In deiner Bibliothek → gesucht in {service}'**
  String searchedIn(String service);

  /// No description provided for @accept.
  ///
  /// In de, this message translates to:
  /// **'Übernehmen'**
  String get accept;

  /// No description provided for @syncLog.
  ///
  /// In de, this message translates to:
  /// **'Protokoll'**
  String get syncLog;

  /// No description provided for @syncIntro.
  ///
  /// In de, this message translates to:
  /// **'Deine Playlists in anderen Diensten aktuell halten.'**
  String get syncIntro;

  /// No description provided for @favoriteSongs.
  ///
  /// In de, this message translates to:
  /// **'Lieblingssongs'**
  String get favoriteSongs;

  /// No description provided for @transferFavorites.
  ///
  /// In de, this message translates to:
  /// **'Lieblingssongs nach {service} übertragen'**
  String transferFavorites(String service);

  /// No description provided for @lastAttemptFailed.
  ///
  /// In de, this message translates to:
  /// **'Letzter Versuch fehlgeschlagen'**
  String get lastAttemptFailed;

  /// No description provided for @neverTransferred.
  ///
  /// In de, this message translates to:
  /// **'Noch nie übertragen'**
  String get neverTransferred;

  /// No description provided for @lastSynced.
  ///
  /// In de, this message translates to:
  /// **'Zuletzt {when}'**
  String lastSynced(String when);

  /// No description provided for @appendOnly.
  ///
  /// In de, this message translates to:
  /// **'nur hinzufügen'**
  String get appendOnly;

  /// No description provided for @syncTo.
  ///
  /// In de, this message translates to:
  /// **'Nach {service} synchronisieren'**
  String syncTo(String service);

  /// No description provided for @synchronize.
  ///
  /// In de, this message translates to:
  /// **'Synchronisieren'**
  String get synchronize;

  /// No description provided for @noSyncTargetsTitle.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Playlist wird übertragen'**
  String get noSyncTargetsTitle;

  /// No description provided for @noSyncTargetsHint.
  ///
  /// In de, this message translates to:
  /// **'Öffne eine Playlist und wähle „In Dienst übertragen …“. Sie erscheint dann hier.'**
  String get noSyncTargetsHint;

  /// No description provided for @toPlaylists.
  ///
  /// In de, this message translates to:
  /// **'Zu den Playlists'**
  String get toPlaylists;

  /// No description provided for @notTransferredAnywhere.
  ///
  /// In de, this message translates to:
  /// **'Wird in keinen Dienst übertragen'**
  String get notTransferredAnywhere;

  /// No description provided for @transferToServiceEllipsis.
  ///
  /// In de, this message translates to:
  /// **'In Dienst übertragen …'**
  String get transferToServiceEllipsis;

  /// No description provided for @neverTransferredLower.
  ///
  /// In de, this message translates to:
  /// **'noch nie übertragen'**
  String get neverTransferredLower;

  /// No description provided for @lastSyncedLower.
  ///
  /// In de, this message translates to:
  /// **'zuletzt {when}'**
  String lastSyncedLower(String when);

  /// No description provided for @syncTarget.
  ///
  /// In de, this message translates to:
  /// **'Sync-Ziel'**
  String get syncTarget;

  /// No description provided for @appendOnlyLong.
  ///
  /// In de, this message translates to:
  /// **'Nur hinzufügen, nie entfernen'**
  String get appendOnlyLong;

  /// No description provided for @removeSyncTarget.
  ///
  /// In de, this message translates to:
  /// **'Sync-Ziel entfernen'**
  String get removeSyncTarget;

  /// No description provided for @removeSyncTargetTitle.
  ///
  /// In de, this message translates to:
  /// **'Sync-Ziel entfernen?'**
  String get removeSyncTargetTitle;

  /// No description provided for @removeSyncTargetText.
  ///
  /// In de, this message translates to:
  /// **'Die Playlist in {service} bleibt bestehen, wird aber nicht mehr aktualisiert.'**
  String removeSyncTargetText(String service);

  /// No description provided for @remove.
  ///
  /// In de, this message translates to:
  /// **'Entfernen'**
  String get remove;

  /// No description provided for @transferToService.
  ///
  /// In de, this message translates to:
  /// **'In Dienst übertragen'**
  String get transferToService;

  /// No description provided for @serviceNotConnected.
  ///
  /// In de, this message translates to:
  /// **'{service} ist nicht verbunden (Einstellungen).'**
  String serviceNotConnected(String service);

  /// No description provided for @createPlaylistIn.
  ///
  /// In de, this message translates to:
  /// **'Neue Playlist in {service} anlegen'**
  String createPlaylistIn(String service);

  /// No description provided for @linkWith.
  ///
  /// In de, this message translates to:
  /// **'Mit „{name}“ verknüpfen'**
  String linkWith(String name);

  /// No description provided for @overwrittenOnFirstSync.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{1 Song} other{{count} Songs}} · wird beim ersten Sync überschrieben'**
  String overwrittenOnFirstSync(int count);

  /// No description provided for @continueToPreview.
  ///
  /// In de, this message translates to:
  /// **'Weiter zur Vorschau'**
  String get continueToPreview;

  /// No description provided for @loadingStateIn.
  ///
  /// In de, this message translates to:
  /// **'Lade Stand in {service} …'**
  String loadingStateIn(String service);

  /// No description provided for @starting.
  ///
  /// In de, this message translates to:
  /// **'Starte …'**
  String get starting;

  /// No description provided for @syncToTitle.
  ///
  /// In de, this message translates to:
  /// **'Sync nach {service}'**
  String syncToTitle(String service);

  /// No description provided for @errorWith.
  ///
  /// In de, this message translates to:
  /// **'Fehler: {error}'**
  String errorWith(String error);

  /// No description provided for @reload.
  ///
  /// In de, this message translates to:
  /// **'Neu laden'**
  String get reload;

  /// No description provided for @syncResult.
  ///
  /// In de, this message translates to:
  /// **'Fertig: {added} hinzugefügt, {removed} entfernt, {moved} verschoben.'**
  String syncResult(int added, int removed, int moved);

  /// No description provided for @syncResultAdopted.
  ///
  /// In de, this message translates to:
  /// **'Fertig: {added} hinzugefügt, {removed} entfernt, {moved} verschoben, {adopted} Änderung(en) aus {service} übernommen.'**
  String syncResultAdopted(
    int added,
    int removed,
    int moved,
    int adopted,
    String service,
  );

  /// No description provided for @syncNotVerified.
  ///
  /// In de, this message translates to:
  /// **'Der Stand im Dienst weicht noch ab. Beim nächsten Sync wird neu verglichen.'**
  String get syncNotVerified;

  /// No description provided for @andMore.
  ///
  /// In de, this message translates to:
  /// **'… und {count} weitere'**
  String andMore(int count);

  /// No description provided for @playlistWillBeCreated.
  ///
  /// In de, this message translates to:
  /// **'Die Playlist wird in {service} neu angelegt.'**
  String playlistWillBeCreated(String service);

  /// No description provided for @allInSync.
  ///
  /// In de, this message translates to:
  /// **'Alles synchron – nichts zu tun.'**
  String get allInSync;

  /// No description provided for @diffAdd.
  ///
  /// In de, this message translates to:
  /// **'{count} hinzufügen'**
  String diffAdd(int count);

  /// No description provided for @diffRemove.
  ///
  /// In de, this message translates to:
  /// **'{count} entfernen'**
  String diffRemove(int count);

  /// No description provided for @diffMove.
  ///
  /// In de, this message translates to:
  /// **'{count} umsortieren'**
  String diffMove(int count);

  /// No description provided for @diffExternal.
  ///
  /// In de, this message translates to:
  /// **'{count} Änderung(en) direkt in {service}'**
  String diffExternal(int count, String service);

  /// No description provided for @importedChangesOverwritten.
  ///
  /// In de, this message translates to:
  /// **'Importierte Playlist: Änderungen in {service} werden überschrieben.'**
  String importedChangesOverwritten(String service);

  /// No description provided for @addedLower.
  ///
  /// In de, this message translates to:
  /// **'hinzugefügt'**
  String get addedLower;

  /// No description provided for @removedLower.
  ///
  /// In de, this message translates to:
  /// **'entfernt'**
  String get removedLower;

  /// No description provided for @discard.
  ///
  /// In de, this message translates to:
  /// **'Verwerfen'**
  String get discard;

  /// No description provided for @notAvailableIn.
  ///
  /// In de, this message translates to:
  /// **'{count} nicht in {service} verfügbar'**
  String notAvailableIn(int count, String service);

  /// No description provided for @notAvailableHint.
  ///
  /// In de, this message translates to:
  /// **'Nicht zugeordnet oder dort nicht abspielbar. Zuordnen lässt sich in der Prüfliste.'**
  String get notAvailableHint;

  /// No description provided for @allowAdoptExisting.
  ///
  /// In de, this message translates to:
  /// **'Die vorhandene Playlist in {service} darf an diese angepasst werden.'**
  String allowAdoptExisting(String service);

  /// No description provided for @backupBeforeSync.
  ///
  /// In de, this message translates to:
  /// **'Vorher wird automatisch ein Backup angelegt.'**
  String get backupBeforeSync;

  /// No description provided for @syncLogTitle.
  ///
  /// In de, this message translates to:
  /// **'Sync-Protokoll'**
  String get syncLogTitle;

  /// No description provided for @noSyncRuns.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Sync-Vorgänge.'**
  String get noSyncRuns;

  /// No description provided for @allSongsTransferred.
  ///
  /// In de, this message translates to:
  /// **'Alle Songs übertragen.'**
  String get allSongsTransferred;

  /// No description provided for @notTransferred.
  ///
  /// In de, this message translates to:
  /// **'Nicht übertragen:'**
  String get notTransferred;

  /// No description provided for @favoritesTo.
  ///
  /// In de, this message translates to:
  /// **'Lieblingssongs nach {service}'**
  String favoritesTo(String service);

  /// No description provided for @favoritesSaved.
  ///
  /// In de, this message translates to:
  /// **'{count} Lieblingssong(s) in {service} gespeichert.'**
  String favoritesSaved(int count, String service);

  /// No description provided for @favoritesAllSaved.
  ///
  /// In de, this message translates to:
  /// **'Alle zugeordneten Lieblingssongs sind schon in {service} gespeichert.'**
  String favoritesAllSaved(String service);

  /// No description provided for @favoritesToAdd.
  ///
  /// In de, this message translates to:
  /// **'{count} Lieblingssong(s) aus anderen Diensten werden in {service} gespeichert, älteste zuerst. Entfernt wird nichts.'**
  String favoritesToAdd(int count, String service);

  /// No description provided for @favoritesUnresolved.
  ///
  /// In de, this message translates to:
  /// **'{count} Song(s) sind {service} noch nicht zugeordnet (erst abgleichen).'**
  String favoritesUnresolved(int count, String service);

  /// No description provided for @transfer.
  ///
  /// In de, this message translates to:
  /// **'Übertragen'**
  String get transfer;

  /// No description provided for @clientIdSaved.
  ///
  /// In de, this message translates to:
  /// **'Client-ID gespeichert'**
  String get clientIdSaved;

  /// No description provided for @connected.
  ///
  /// In de, this message translates to:
  /// **'Verbunden'**
  String get connected;

  /// No description provided for @connectedAs.
  ///
  /// In de, this message translates to:
  /// **'Verbunden als {user}'**
  String connectedAs(String user);

  /// No description provided for @likedInLibrary.
  ///
  /// In de, this message translates to:
  /// **'{count} Lieblingssongs in der Bibliothek'**
  String likedInLibrary(int count);

  /// No description provided for @notConnected.
  ///
  /// In de, this message translates to:
  /// **'Nicht verbunden'**
  String get notConnected;

  /// No description provided for @notSetUp.
  ///
  /// In de, this message translates to:
  /// **'Noch nicht eingerichtet'**
  String get notSetUp;

  /// No description provided for @setupOnce.
  ///
  /// In de, this message translates to:
  /// **'Einrichtung (einmalig)'**
  String get setupOnce;

  /// No description provided for @enterRedirectUri.
  ///
  /// In de, this message translates to:
  /// **'Diese Redirect-URI eintragen:'**
  String get enterRedirectUri;

  /// No description provided for @redirectUriCopied.
  ///
  /// In de, this message translates to:
  /// **'Redirect-URI kopiert'**
  String get redirectUriCopied;

  /// No description provided for @pasteClientId.
  ///
  /// In de, this message translates to:
  /// **'Die Client-ID der App hier einfügen:'**
  String get pasteClientId;

  /// No description provided for @clientIdLabel.
  ///
  /// In de, this message translates to:
  /// **'{service}-Client-ID'**
  String clientIdLabel(String service);

  /// No description provided for @openDeveloperPortal.
  ///
  /// In de, this message translates to:
  /// **'{service}-Entwicklerportal öffnen'**
  String openDeveloperPortal(String service);

  /// No description provided for @loginFailed.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung fehlgeschlagen'**
  String get loginFailed;

  /// No description provided for @connectWith.
  ///
  /// In de, this message translates to:
  /// **'Mit {service} verbinden'**
  String connectWith(String service);

  /// No description provided for @importLibrary.
  ///
  /// In de, this message translates to:
  /// **'{service}-Bibliothek importieren'**
  String importLibrary(String service);

  /// No description provided for @disconnectFailed.
  ///
  /// In de, this message translates to:
  /// **'Trennen fehlgeschlagen'**
  String get disconnectFailed;

  /// No description provided for @disconnect.
  ///
  /// In de, this message translates to:
  /// **'Trennen'**
  String get disconnect;

  /// No description provided for @passwordTooShort.
  ///
  /// In de, this message translates to:
  /// **'Bitte mindestens 8 Zeichen.'**
  String get passwordTooShort;

  /// No description provided for @passwordsDiffer.
  ///
  /// In de, this message translates to:
  /// **'Die beiden Passwörter sind verschieden.'**
  String get passwordsDiffer;

  /// No description provided for @passwordWrong.
  ///
  /// In de, this message translates to:
  /// **'Das Passwort ist falsch.'**
  String get passwordWrong;

  /// No description provided for @somethingFailed.
  ///
  /// In de, this message translates to:
  /// **'Das hat nicht geklappt: {error}'**
  String somethingFailed(String error);

  /// No description provided for @forgotPassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort vergessen?'**
  String get forgotPassword;

  /// No description provided for @forgotPasswordText.
  ///
  /// In de, this message translates to:
  /// **'Dann lassen sich die gespeicherten Anmeldungen nicht mehr öffnen. Du kannst ein neues Passwort festlegen und dich bei Spotify, Tidal und Last.fm neu anmelden. Deine Musikbibliothek bleibt erhalten.'**
  String get forgotPasswordText;

  /// No description provided for @resetSignIns.
  ///
  /// In de, this message translates to:
  /// **'Anmeldungen zurücksetzen'**
  String get resetSignIns;

  /// No description provided for @unlockTitle.
  ///
  /// In de, this message translates to:
  /// **'MusicHub entsperren'**
  String get unlockTitle;

  /// No description provided for @noKeyringTitle.
  ///
  /// In de, this message translates to:
  /// **'Kein Schlüsselspeicher gefunden'**
  String get noKeyringTitle;

  /// No description provided for @unlockText.
  ///
  /// In de, this message translates to:
  /// **'Deine Anmeldungen bei Spotify, Tidal und Last.fm sind mit einem Passwort geschützt.'**
  String get unlockText;

  /// No description provided for @noKeyringText.
  ///
  /// In de, this message translates to:
  /// **'MusicHub speichert Anmeldungen normalerweise im Schlüsselspeicher des Systems (GNOME Keyring oder KWallet). Der läuft hier nicht. Du kannst die Anmeldungen stattdessen mit einem Passwort verschlüsseln; das fragt MusicHub dann bei jedem Start ab.'**
  String get noKeyringText;

  /// No description provided for @password.
  ///
  /// In de, this message translates to:
  /// **'Passwort'**
  String get password;

  /// No description provided for @repeatPassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort wiederholen'**
  String get repeatPassword;

  /// No description provided for @unlock.
  ///
  /// In de, this message translates to:
  /// **'Entsperren'**
  String get unlock;

  /// No description provided for @setPassword.
  ///
  /// In de, this message translates to:
  /// **'Passwort festlegen'**
  String get setPassword;

  /// No description provided for @continueWithoutSaving.
  ///
  /// In de, this message translates to:
  /// **'Ohne Speichern weiter (Anmeldungen gelten bis zum Beenden)'**
  String get continueWithoutSaving;

  /// No description provided for @keyringTip.
  ///
  /// In de, this message translates to:
  /// **'Tipp: Mit installiertem gnome-keyring (oder KWallet) braucht MusicHub kein eigenes Passwort.'**
  String get keyringTip;

  /// No description provided for @lastfmEnterUser.
  ///
  /// In de, this message translates to:
  /// **'Bitte deinen Last.fm-Nutzernamen eingeben.'**
  String get lastfmEnterUser;

  /// No description provided for @lastfmKeyFormat.
  ///
  /// In de, this message translates to:
  /// **'Ein Last.fm-API-Key besteht aus 32 Zeichen (0–9, a–f).'**
  String get lastfmKeyFormat;

  /// No description provided for @lastfmConnected.
  ///
  /// In de, this message translates to:
  /// **'Last.fm verbunden: {user} ({count} Scrobbles)'**
  String lastfmConnected(String user, int count);

  /// No description provided for @lastfmDeleteTitle.
  ///
  /// In de, this message translates to:
  /// **'Last.fm-Daten löschen?'**
  String get lastfmDeleteTitle;

  /// No description provided for @lastfmDeleteText.
  ///
  /// In de, this message translates to:
  /// **'Alle aus Last.fm importierten Scrobbles werden aus den Statistiken entfernt. Ein erneuter Import holt sie wieder.'**
  String get lastfmDeleteText;

  /// No description provided for @scrobblesDeleted.
  ///
  /// In de, this message translates to:
  /// **'{count} Scrobbles gelöscht'**
  String scrobblesDeleted(int count);

  /// No description provided for @connectedAsLower.
  ///
  /// In de, this message translates to:
  /// **'verbunden als {user}'**
  String connectedAsLower(String user);

  /// No description provided for @notSetUpLower.
  ///
  /// In de, this message translates to:
  /// **'nicht eingerichtet'**
  String get notSetUpLower;

  /// No description provided for @lastfmIntro.
  ///
  /// In de, this message translates to:
  /// **'Für die Tidal-Hörhistorie: Tidal scrobbelt zu Last.fm (in der Tidal-App unter Einstellungen → Last.fm verbinden). Die App liest die Scrobbles mit deinem eigenen API-Key.'**
  String get lastfmIntro;

  /// No description provided for @lastfmKeyHowto.
  ///
  /// In de, this message translates to:
  /// **'API-Key anlegen: auf last.fm/api/account/create ein Formular ausfüllen (Name z. B. „MusicHub privat“, Callback leer lassen). Angezeigt wird der „API key“.'**
  String get lastfmKeyHowto;

  /// No description provided for @createApiKey.
  ///
  /// In de, this message translates to:
  /// **'API-Key anlegen'**
  String get createApiKey;

  /// No description provided for @lastfmUser.
  ///
  /// In de, this message translates to:
  /// **'Last.fm-Nutzername'**
  String get lastfmUser;

  /// No description provided for @apiKey.
  ///
  /// In de, this message translates to:
  /// **'API-Key'**
  String get apiKey;

  /// No description provided for @connect.
  ///
  /// In de, this message translates to:
  /// **'Verbinden'**
  String get connect;

  /// No description provided for @nothingImported.
  ///
  /// In de, this message translates to:
  /// **'Noch nichts importiert.'**
  String get nothingImported;

  /// No description provided for @scrobblesImported.
  ///
  /// In de, this message translates to:
  /// **'{count} Scrobbles importiert, neuester vom {date}.'**
  String scrobblesImported(int count, String date);

  /// No description provided for @importHistory.
  ///
  /// In de, this message translates to:
  /// **'Hörhistorie importieren'**
  String get importHistory;

  /// No description provided for @fetchNewScrobbles.
  ///
  /// In de, this message translates to:
  /// **'Neue Scrobbles holen'**
  String get fetchNewScrobbles;

  /// No description provided for @lastfmDeleteData.
  ///
  /// In de, this message translates to:
  /// **'Last.fm-Daten löschen'**
  String get lastfmDeleteData;

  /// No description provided for @spotifyExportZip.
  ///
  /// In de, this message translates to:
  /// **'Spotify-Datenexport (ZIP)'**
  String get spotifyExportZip;

  /// No description provided for @backupCreated.
  ///
  /// In de, this message translates to:
  /// **'Backup erstellt: {file}'**
  String backupCreated(String file);

  /// No description provided for @backupFailed.
  ///
  /// In de, this message translates to:
  /// **'Backup fehlgeschlagen: {error}'**
  String backupFailed(String error);

  /// No description provided for @upToDate.
  ///
  /// In de, this message translates to:
  /// **'MusicHub ist aktuell (Version {version}).'**
  String upToDate(String version);

  /// No description provided for @versionAvailable.
  ///
  /// In de, this message translates to:
  /// **'Version {version} ist verfügbar'**
  String versionAvailable(String version);

  /// No description provided for @youHaveVersion.
  ///
  /// In de, this message translates to:
  /// **'Du hast Version {version}.'**
  String youHaveVersion(String version);

  /// No description provided for @textFile.
  ///
  /// In de, this message translates to:
  /// **'Textdatei'**
  String get textFile;

  /// No description provided for @errorReportSaved.
  ///
  /// In de, this message translates to:
  /// **'Fehlerbericht gespeichert. Du kannst die Datei jetzt weitergeben.'**
  String get errorReportSaved;

  /// No description provided for @errorReportFailed.
  ///
  /// In de, this message translates to:
  /// **'Fehlerbericht konnte nicht gespeichert werden: {error}'**
  String errorReportFailed(String error);

  /// No description provided for @secretsSystem.
  ///
  /// In de, this message translates to:
  /// **'Schlüsselspeicher des Systems'**
  String get secretsSystem;

  /// No description provided for @secretsPassword.
  ///
  /// In de, this message translates to:
  /// **'mit deinem Passwort verschlüsselt'**
  String get secretsPassword;

  /// No description provided for @secretsSession.
  ///
  /// In de, this message translates to:
  /// **'nur bis zum Beenden (nicht gespeichert)'**
  String get secretsSession;

  /// No description provided for @secretsLocked.
  ///
  /// In de, this message translates to:
  /// **'gesperrt'**
  String get secretsLocked;

  /// No description provided for @servicesSection.
  ///
  /// In de, this message translates to:
  /// **'Dienste'**
  String get servicesSection;

  /// No description provided for @tidalSetupSteps.
  ///
  /// In de, this message translates to:
  /// **'Im Tidal-Developer-Portal eine App anlegen und die Scopes „user.read, collection.read/write, playlists.read/write, search.read“ aktivieren.'**
  String get tidalSetupSteps;

  /// No description provided for @spotifySetupSteps.
  ///
  /// In de, this message translates to:
  /// **'Im Spotify-Developer-Dashboard eine App anlegen (Web API auswählen).'**
  String get spotifySetupSteps;

  /// No description provided for @spotifyPremiumNote.
  ///
  /// In de, this message translates to:
  /// **'Hinweis: Spotify verlangt für eigene Entwickler-Apps ein Premium-Abo des App-Besitzers. Ohne Premium: den Datenexport importieren.'**
  String get spotifyPremiumNote;

  /// No description provided for @importDataExport.
  ///
  /// In de, this message translates to:
  /// **'Datenexport importieren (ZIP)'**
  String get importDataExport;

  /// No description provided for @importHistoryFile.
  ///
  /// In de, this message translates to:
  /// **'Hörhistorie importieren (ZIP/JSON)'**
  String get importHistoryFile;

  /// No description provided for @languageSection.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get languageSection;

  /// No description provided for @language.
  ///
  /// In de, this message translates to:
  /// **'Sprache'**
  String get language;

  /// No description provided for @languageSystem.
  ///
  /// In de, this message translates to:
  /// **'Systemsprache'**
  String get languageSystem;

  /// No description provided for @dataSection.
  ///
  /// In de, this message translates to:
  /// **'Daten'**
  String get dataSection;

  /// No description provided for @createBackupNow.
  ///
  /// In de, this message translates to:
  /// **'Backup jetzt erstellen'**
  String get createBackupNow;

  /// No description provided for @noBackupsYet.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Backups'**
  String get noBackupsYet;

  /// No description provided for @backupsAvailable.
  ///
  /// In de, this message translates to:
  /// **'{count} Backup(s) vorhanden'**
  String backupsAvailable(int count);

  /// No description provided for @database.
  ///
  /// In de, this message translates to:
  /// **'Datenbank'**
  String get database;

  /// No description provided for @schemaVersion.
  ///
  /// In de, this message translates to:
  /// **'Schema-Version {version}'**
  String schemaVersion(int version);

  /// No description provided for @dataFolder.
  ///
  /// In de, this message translates to:
  /// **'Datenordner'**
  String get dataFolder;

  /// No description provided for @helpSection.
  ///
  /// In de, this message translates to:
  /// **'Hilfe & Info'**
  String get helpSection;

  /// No description provided for @openSetupWizard.
  ///
  /// In de, this message translates to:
  /// **'Einrichtungsassistent öffnen'**
  String get openSetupWizard;

  /// No description provided for @openSetupWizardHint.
  ///
  /// In de, this message translates to:
  /// **'Dienste Schritt für Schritt verbinden'**
  String get openSetupWizardHint;

  /// No description provided for @exportErrorReport.
  ///
  /// In de, this message translates to:
  /// **'Fehlerbericht exportieren'**
  String get exportErrorReport;

  /// No description provided for @exportErrorReportHint.
  ///
  /// In de, this message translates to:
  /// **'Protokoll ohne Anmeldedaten, Namen oder Songs, zum Weitergeben bei Problemen'**
  String get exportErrorReportHint;

  /// No description provided for @versionLabel.
  ///
  /// In de, this message translates to:
  /// **'Version {version}'**
  String versionLabel(String version);

  /// No description provided for @updateCheckOff.
  ///
  /// In de, this message translates to:
  /// **'Update-Prüfung in diesem Build aus'**
  String get updateCheckOff;

  /// No description provided for @checkForUpdates.
  ///
  /// In de, this message translates to:
  /// **'Nach Updates suchen'**
  String get checkForUpdates;

  /// No description provided for @signInsStored.
  ///
  /// In de, this message translates to:
  /// **'Anmeldungen gespeichert'**
  String get signInsStored;

  /// No description provided for @deviceId.
  ///
  /// In de, this message translates to:
  /// **'Geräte-ID'**
  String get deviceId;

  /// No description provided for @spotifyHistoryFiles.
  ///
  /// In de, this message translates to:
  /// **'Spotify-Hörhistorie (ZIP oder JSON)'**
  String get spotifyHistoryFiles;

  /// No description provided for @rangeLast4Weeks.
  ///
  /// In de, this message translates to:
  /// **'letzte 4 Wochen'**
  String get rangeLast4Weeks;

  /// No description provided for @rangeLast6Months.
  ///
  /// In de, this message translates to:
  /// **'letzte 6 Monate'**
  String get rangeLast6Months;

  /// No description provided for @rangeLast12Months.
  ///
  /// In de, this message translates to:
  /// **'letzte 12 Monate'**
  String get rangeLast12Months;

  /// No description provided for @rangeAllTime.
  ///
  /// In de, this message translates to:
  /// **'gesamt'**
  String get rangeAllTime;

  /// No description provided for @noneInLibrary.
  ///
  /// In de, this message translates to:
  /// **'Keiner dieser Songs ist in der Bibliothek – nichts zu speichern.'**
  String get noneInLibrary;

  /// No description provided for @topSongsPlaylistName.
  ///
  /// In de, this message translates to:
  /// **'Top-Songs ({range})'**
  String topSongsPlaylistName(String range);

  /// No description provided for @playlistCreated.
  ///
  /// In de, this message translates to:
  /// **'Playlist „{name}“ mit {count, plural, =1{1 Song} other{{count} Songs}} angelegt.'**
  String playlistCreated(String name, int count);

  /// No description provided for @playlistCreatedSkipped.
  ///
  /// In de, this message translates to:
  /// **'Playlist „{name}“ mit {count, plural, =1{1 Song} other{{count} Songs}} angelegt ({skipped} ohne Bibliothekseintrag übersprungen).'**
  String playlistCreatedSkipped(String name, int count, int skipped);

  /// No description provided for @bucketDay.
  ///
  /// In de, this message translates to:
  /// **'Tag'**
  String get bucketDay;

  /// No description provided for @bucketWeek.
  ///
  /// In de, this message translates to:
  /// **'Woche'**
  String get bucketWeek;

  /// No description provided for @bucketMonth.
  ///
  /// In de, this message translates to:
  /// **'Monat'**
  String get bucketMonth;

  /// No description provided for @bucketYear.
  ///
  /// In de, this message translates to:
  /// **'Jahr'**
  String get bucketYear;

  /// No description provided for @minPlaySeconds.
  ///
  /// In de, this message translates to:
  /// **'Spotify-Wiedergabe zählt ab {seconds} s'**
  String minPlaySeconds(int seconds);

  /// No description provided for @lastfmOnlyGapDays.
  ///
  /// In de, this message translates to:
  /// **'Last.fm nur für Tage ohne Spotify-Daten'**
  String get lastfmOnlyGapDays;

  /// No description provided for @importSpotifyHistoryEllipsis.
  ///
  /// In de, this message translates to:
  /// **'Spotify-Hörhistorie importieren …'**
  String get importSpotifyHistoryEllipsis;

  /// No description provided for @preset4Weeks.
  ///
  /// In de, this message translates to:
  /// **'4 Wochen'**
  String get preset4Weeks;

  /// No description provided for @preset6Months.
  ///
  /// In de, this message translates to:
  /// **'6 Monate'**
  String get preset6Months;

  /// No description provided for @preset12Months.
  ///
  /// In de, this message translates to:
  /// **'12 Monate'**
  String get preset12Months;

  /// No description provided for @presetAll.
  ///
  /// In de, this message translates to:
  /// **'Gesamt'**
  String get presetAll;

  /// No description provided for @statPlays.
  ///
  /// In de, this message translates to:
  /// **'Wiedergaben'**
  String get statPlays;

  /// No description provided for @statListeningTime.
  ///
  /// In de, this message translates to:
  /// **'Hörzeit'**
  String get statListeningTime;

  /// No description provided for @statSongs.
  ///
  /// In de, this message translates to:
  /// **'Songs'**
  String get statSongs;

  /// No description provided for @statArtists.
  ///
  /// In de, this message translates to:
  /// **'Künstler'**
  String get statArtists;

  /// No description provided for @statAlbums.
  ///
  /// In de, this message translates to:
  /// **'Alben'**
  String get statAlbums;

  /// No description provided for @listeningTimePer.
  ///
  /// In de, this message translates to:
  /// **'Hörzeit je {bucket}'**
  String listeningTimePer(String bucket);

  /// No description provided for @saveAsPlaylist.
  ///
  /// In de, this message translates to:
  /// **'Als Playlist speichern'**
  String get saveAsPlaylist;

  /// No description provided for @noPlaysInRange.
  ///
  /// In de, this message translates to:
  /// **'Keine Wiedergaben in diesem Zeitraum.'**
  String get noPlaysInRange;

  /// No description provided for @dataFromLastfm.
  ///
  /// In de, this message translates to:
  /// **'Daten von Last.fm'**
  String get dataFromLastfm;

  /// No description provided for @noHistoryYet.
  ///
  /// In de, this message translates to:
  /// **'Noch keine Hörhistorie'**
  String get noHistoryYet;

  /// No description provided for @noHistoryHint.
  ///
  /// In de, this message translates to:
  /// **'Importiere deine Spotify-Hörhistorie (Datenexport „Erweiterte Streaming-Historie“, ZIP oder die JSON-Dateien) oder verbinde Last.fm für die Tidal-Historie.'**
  String get noHistoryHint;

  /// No description provided for @importSpotifyHistory.
  ///
  /// In de, this message translates to:
  /// **'Spotify-Hörhistorie importieren'**
  String get importSpotifyHistory;

  /// No description provided for @setUpLastfm.
  ///
  /// In de, this message translates to:
  /// **'Last.fm einrichten'**
  String get setUpLastfm;

  /// No description provided for @weekFrom.
  ///
  /// In de, this message translates to:
  /// **'Woche ab {date}'**
  String weekFrom(String date);

  /// No description provided for @playsCount.
  ///
  /// In de, this message translates to:
  /// **'{count} Wiedergaben'**
  String playsCount(String count);

  /// No description provided for @noData.
  ///
  /// In de, this message translates to:
  /// **'Keine Daten'**
  String get noData;

  /// No description provided for @wizardTitle.
  ///
  /// In de, this message translates to:
  /// **'MusicHub einrichten'**
  String get wizardTitle;

  /// No description provided for @setUpLater.
  ///
  /// In de, this message translates to:
  /// **'Später einrichten'**
  String get setUpLater;

  /// No description provided for @stepOf.
  ///
  /// In de, this message translates to:
  /// **'Schritt {step} von {total}'**
  String stepOf(int step, int total);

  /// No description provided for @back.
  ///
  /// In de, this message translates to:
  /// **'Zurück'**
  String get back;

  /// No description provided for @letsGo.
  ///
  /// In de, this message translates to:
  /// **'Los geht’s'**
  String get letsGo;

  /// No description provided for @next.
  ///
  /// In de, this message translates to:
  /// **'Weiter'**
  String get next;

  /// No description provided for @welcomeTitle.
  ///
  /// In de, this message translates to:
  /// **'Willkommen bei MusicHub'**
  String get welcomeTitle;

  /// No description provided for @welcomeText.
  ///
  /// In de, this message translates to:
  /// **'MusicHub holt deine Musik aus Spotify und Tidal an einen Ort. Dort kannst du sie sortieren, Playlists pflegen und sie wieder an Tidal (später auch Spotify) schicken. Dazu kommen Statistiken zu deiner Hörhistorie.'**
  String get welcomeText;

  /// No description provided for @welcomeDevAppHint.
  ///
  /// In de, this message translates to:
  /// **'Spotify und Tidal lassen fremde Programme nur über eine eigene „Entwickler-App“ zu. Die legst du einmalig auf deren Webseiten an; das ist kostenlos und dauert je Dienst etwa 5 Minuten. Der Assistent zeigt dir jeden Schritt. Deine Daten bleiben auf diesem Computer.'**
  String get welcomeDevAppHint;

  /// No description provided for @welcomeSkipHint.
  ///
  /// In de, this message translates to:
  /// **'Du kannst jeden Schritt überspringen und später unter „Einstellungen“ nachholen.'**
  String get welcomeSkipHint;

  /// No description provided for @whichServices.
  ///
  /// In de, this message translates to:
  /// **'Welche Dienste nutzt du?'**
  String get whichServices;

  /// No description provided for @chooseServices.
  ///
  /// In de, this message translates to:
  /// **'Wähle alles, was du einrichten möchtest.'**
  String get chooseServices;

  /// No description provided for @optionTidal.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek importieren und Playlists zu Tidal synchronisieren.'**
  String get optionTidal;

  /// No description provided for @optionSpotifyApiTitle.
  ///
  /// In de, this message translates to:
  /// **'Spotify (Verbindung)'**
  String get optionSpotifyApiTitle;

  /// No description provided for @optionSpotifyApi.
  ///
  /// In de, this message translates to:
  /// **'Bibliothek direkt aus Spotify laden. Braucht eine Entwickler-App: entweder deine eigene (mit Premium) oder die Client-ID von jemandem, der dich eingetragen hat.'**
  String get optionSpotifyApi;

  /// No description provided for @optionSpotifyExportTitle.
  ///
  /// In de, this message translates to:
  /// **'Spotify (Datenexport)'**
  String get optionSpotifyExportTitle;

  /// No description provided for @optionSpotifyExport.
  ///
  /// In de, this message translates to:
  /// **'Ohne Premium: Bibliothek und Hörhistorie aus dem Datenexport von Spotify einlesen.'**
  String get optionSpotifyExport;

  /// No description provided for @optionLastfm.
  ///
  /// In de, this message translates to:
  /// **'Hörhistorie aus Last.fm-Scrobbles, z. B. für Tidal. Für Statistiken.'**
  String get optionLastfm;

  /// No description provided for @spotifyExportTitle.
  ///
  /// In de, this message translates to:
  /// **'Spotify-Datenexport'**
  String get spotifyExportTitle;

  /// No description provided for @spotifyExportIntro.
  ///
  /// In de, this message translates to:
  /// **'Spotify gibt dir auf Anfrage eine Kopie deiner Daten. Damit kommen Lieblingssongs, Playlists und Hörhistorie ohne Entwickler-App und ohne Premium in MusicHub.'**
  String get spotifyExportIntro;

  /// No description provided for @haveFilesAlready.
  ///
  /// In de, this message translates to:
  /// **'Du hast die Dateien schon?'**
  String get haveFilesAlready;

  /// No description provided for @spotifyAccountDataZip.
  ///
  /// In de, this message translates to:
  /// **'Spotify-Kontodaten (ZIP)'**
  String get spotifyAccountDataZip;

  /// No description provided for @importAccountData.
  ///
  /// In de, this message translates to:
  /// **'Kontodaten importieren (ZIP)'**
  String get importAccountData;

  /// No description provided for @exportLaterHint.
  ///
  /// In de, this message translates to:
  /// **'Sonst: später unter Einstellungen → Spotify importieren, sobald die E-Mail von Spotify da ist.'**
  String get exportLaterHint;

  /// No description provided for @lastfmWizardIntro.
  ///
  /// In de, this message translates to:
  /// **'Tidal gibt keine Hörhistorie heraus. Wenn Tidal zu Last.fm „scrobbelt“ (in der Tidal-App unter Einstellungen → Last.fm einschalten), holt MusicHub die Historie von dort.'**
  String get lastfmWizardIntro;

  /// No description provided for @connectService.
  ///
  /// In de, this message translates to:
  /// **'{service} verbinden'**
  String connectService(String service);

  /// No description provided for @connectedContinue.
  ///
  /// In de, this message translates to:
  /// **'Verbunden. Weiter mit „Weiter“.'**
  String get connectedContinue;

  /// No description provided for @connectedAsContinue.
  ///
  /// In de, this message translates to:
  /// **'Verbunden als {user}. Weiter mit „Weiter“.'**
  String connectedAsContinue(String user);

  /// No description provided for @ownDevApp.
  ///
  /// In de, this message translates to:
  /// **'Eigene Entwickler-App'**
  String get ownDevApp;

  /// No description provided for @getClientId.
  ///
  /// In de, this message translates to:
  /// **'Client-ID bekommen'**
  String get getClientId;

  /// No description provided for @reconnect.
  ///
  /// In de, this message translates to:
  /// **'Neu verbinden'**
  String get reconnect;

  /// No description provided for @connectAndTest.
  ///
  /// In de, this message translates to:
  /// **'Verbinden und testen'**
  String get connectAndTest;

  /// No description provided for @browserLoginOpened.
  ///
  /// In de, this message translates to:
  /// **'Im Browser hat sich die Anmeldung von {service} geöffnet. Melde dich an und bestätige den Zugriff. Danach geht es hier automatisch weiter.'**
  String browserLoginOpened(String service);

  /// No description provided for @browserErrorQuestion.
  ///
  /// In de, this message translates to:
  /// **'Fehlermeldung im Browser?'**
  String get browserErrorQuestion;

  /// No description provided for @importLastfmHistory.
  ///
  /// In de, this message translates to:
  /// **'Last.fm-Hörhistorie importieren'**
  String get importLastfmHistory;

  /// No description provided for @almostDone.
  ///
  /// In de, this message translates to:
  /// **'Fast fertig'**
  String get almostDone;

  /// No description provided for @connectedLower.
  ///
  /// In de, this message translates to:
  /// **'verbunden'**
  String get connectedLower;

  /// No description provided for @setUpDoneLower.
  ///
  /// In de, this message translates to:
  /// **'eingerichtet'**
  String get setUpDoneLower;

  /// No description provided for @firstImport.
  ///
  /// In de, this message translates to:
  /// **'Erster Import'**
  String get firstImport;

  /// No description provided for @importRunsInBackground.
  ///
  /// In de, this message translates to:
  /// **'Der Import läuft im Hintergrund, den Fortschritt siehst du unten im Fenster.'**
  String get importRunsInBackground;

  /// No description provided for @afterImportHint.
  ///
  /// In de, this message translates to:
  /// **'Nach dem Import: In der „Prüfliste“ den Abgleich starten. Dann weiß MusicHub, welcher Spotify-Song zu welchem Tidal-Song gehört, und kann Playlists übertragen.'**
  String get afterImportHint;

  /// No description provided for @copied.
  ///
  /// In de, this message translates to:
  /// **'Kopiert'**
  String get copied;

  /// No description provided for @openSite.
  ///
  /// In de, this message translates to:
  /// **'{site} öffnen'**
  String openSite(String site);

  /// No description provided for @tidalStep1.
  ///
  /// In de, this message translates to:
  /// **'Öffne das Tidal-Developer-Portal und melde dich mit deinem Tidal-Konto an.'**
  String get tidalStep1;

  /// No description provided for @tidalStep2.
  ///
  /// In de, this message translates to:
  /// **'Lege eine neue App an („Create new app“). Der Name ist egal, z. B. „MusicHub“.'**
  String get tidalStep2;

  /// No description provided for @tidalStep3.
  ///
  /// In de, this message translates to:
  /// **'Trage in den Einstellungen der App diese Redirect-URI ein und speichere:'**
  String get tidalStep3;

  /// No description provided for @tidalStep4.
  ///
  /// In de, this message translates to:
  /// **'Aktiviere die Berechtigungen (Scopes): user.read, collection.read, collection.write, playlists.read, playlists.write und search.read.'**
  String get tidalStep4;

  /// No description provided for @tidalStep5.
  ///
  /// In de, this message translates to:
  /// **'Kopiere die „Client ID“ der App und füge sie unten ein.'**
  String get tidalStep5;

  /// No description provided for @spotifyStep1.
  ///
  /// In de, this message translates to:
  /// **'Öffne das Spotify-Developer-Dashboard und melde dich mit deinem Spotify-Konto an. Spotify verlangt dafür ein Premium-Abo.'**
  String get spotifyStep1;

  /// No description provided for @spotifyStep2.
  ///
  /// In de, this message translates to:
  /// **'Klicke auf „Create app“. Name und Beschreibung sind egal, z. B. „MusicHub“.'**
  String get spotifyStep2;

  /// No description provided for @spotifyStep3.
  ///
  /// In de, this message translates to:
  /// **'Trage bei „Redirect URIs“ genau diese Adresse ein und klicke auf „Add“:'**
  String get spotifyStep3;

  /// No description provided for @spotifyStep4.
  ///
  /// In de, this message translates to:
  /// **'Hake bei „Which API/SDKs“ die „Web API“ an, stimme den Bedingungen zu und klicke auf „Save“.'**
  String get spotifyStep4;

  /// No description provided for @spotifyStep5.
  ///
  /// In de, this message translates to:
  /// **'Öffne die App, dann „Settings“, kopiere die „Client ID“ und füge sie unten ein.'**
  String get spotifyStep5;

  /// No description provided for @spotifySharedStep1.
  ///
  /// In de, this message translates to:
  /// **'Jemand mit Spotify Premium hat eine Entwickler-App und gibt dir die Client-ID. Gib dieser Person die E-Mail-Adresse deines Spotify-Kontos.'**
  String get spotifySharedStep1;

  /// No description provided for @spotifySharedStep2.
  ///
  /// In de, this message translates to:
  /// **'Die Person trägt dich im Spotify-Developer-Dashboard unter „User Management“ ein (bis zu 5 Personen pro App).'**
  String get spotifySharedStep2;

  /// No description provided for @spotifySharedStep3.
  ///
  /// In de, this message translates to:
  /// **'Füge die Client-ID unten ein und verbinde dich mit deinem eigenen Spotify-Konto.'**
  String get spotifySharedStep3;

  /// No description provided for @spotifyExportStep1.
  ///
  /// In de, this message translates to:
  /// **'Öffne auf spotify.com die Datenschutz-Einstellungen deines Kontos.'**
  String get spotifyExportStep1;

  /// No description provided for @openPrivacySettings.
  ///
  /// In de, this message translates to:
  /// **'Datenschutz-Einstellungen öffnen'**
  String get openPrivacySettings;

  /// No description provided for @spotifyExportStep2.
  ///
  /// In de, this message translates to:
  /// **'Fordere unter „Deine Daten herunterladen“ die „Kontodaten“ an (Bibliothek und Playlists, kommt nach wenigen Tagen) und die „Erweiterte Streaming-Historie“ (Hörhistorie, kann bis zu 30 Tage dauern).'**
  String get spotifyExportStep2;

  /// No description provided for @spotifyExportStep3.
  ///
  /// In de, this message translates to:
  /// **'Bestätige die E-Mail von Spotify. Sobald die Daten fertig sind, kommt eine weitere E-Mail mit dem Download (ZIP-Datei).'**
  String get spotifyExportStep3;

  /// No description provided for @lastfmStep1.
  ///
  /// In de, this message translates to:
  /// **'Lege mit deinem Last.fm-Konto einen kostenlosen API-Key an. Bei „Callback URL“ nichts eintragen.'**
  String get lastfmStep1;

  /// No description provided for @lastfmStep2.
  ///
  /// In de, this message translates to:
  /// **'Trage unten deinen Last.fm-Nutzernamen und den API-Key ein und klicke auf „Verbinden“.'**
  String get lastfmStep2;

  /// No description provided for @troubleRedirect.
  ///
  /// In de, this message translates to:
  /// **'Die Redirect-URI im Dashboard stimmt nicht genau. Kopiere sie mit dem Knopf oben, trage sie ein, klicke auf „Add“ und unten auf „Save“.'**
  String get troubleRedirect;

  /// No description provided for @troubleClient.
  ///
  /// In de, this message translates to:
  /// **'Die Client-ID ist falsch. Kopiere sie noch einmal aus „Settings“.'**
  String get troubleClient;

  /// No description provided for @troubleNotRegistered.
  ///
  /// In de, this message translates to:
  /// **'Dein Spotify-Konto fehlt unter „User Management“ der Entwickler-App. Der App-Besitzer muss dich mit der E-Mail-Adresse deines Spotify-Kontos eintragen.'**
  String get troubleNotRegistered;

  /// No description provided for @playlistToService.
  ///
  /// In de, this message translates to:
  /// **'„{name}“ → {service}'**
  String playlistToService(String name, String service);

  /// No description provided for @errServiceGeneric.
  ///
  /// In de, this message translates to:
  /// **'Der Dienst'**
  String get errServiceGeneric;

  /// No description provided for @errLoginCancelled.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung abgebrochen.'**
  String get errLoginCancelled;

  /// No description provided for @errAccessDenied.
  ///
  /// In de, this message translates to:
  /// **'Du hast den Zugriff im Browser abgelehnt. Starte die Anmeldung neu und klicke dort auf „Zustimmen“.'**
  String get errAccessDenied;

  /// No description provided for @errNotConnected.
  ///
  /// In de, this message translates to:
  /// **'{service} ist nicht verbunden. Bitte zuerst anmelden.'**
  String errNotConnected(String service);

  /// No description provided for @errInvalidClient.
  ///
  /// In de, this message translates to:
  /// **'Die Client-ID wird nicht erkannt. Kopiere sie noch einmal aus dem Entwicklerportal (ohne Leerzeichen).'**
  String get errInvalidClient;

  /// No description provided for @errRedirect.
  ///
  /// In de, this message translates to:
  /// **'Die Redirect-URI stimmt nicht überein. Trage sie im Entwicklerportal genau so ein, wie MusicHub sie anzeigt, und speichere die App-Einstellungen dort.'**
  String get errRedirect;

  /// No description provided for @errInvalidGrant.
  ///
  /// In de, this message translates to:
  /// **'Die Anmeldung ist abgelaufen oder wurde widerrufen. Bitte erneut verbinden.'**
  String get errInvalidGrant;

  /// No description provided for @errLoginTimeout.
  ///
  /// In de, this message translates to:
  /// **'Vom Browser kam keine Rückmeldung. Meist stimmt die Redirect-URI oder die Client-ID nicht. Sieh im Browserfenster nach, ob dort eine Fehlermeldung steht.'**
  String get errLoginTimeout;

  /// No description provided for @errState.
  ///
  /// In de, this message translates to:
  /// **'Die Anmeldung kam aus einem veralteten Browserfenster. Schließe es und starte die Anmeldung neu.'**
  String get errState;

  /// No description provided for @errSignInAgain.
  ///
  /// In de, this message translates to:
  /// **'{service}: Bitte erneut anmelden.'**
  String errSignInAgain(String service);

  /// No description provided for @errLoginFailed.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung fehlgeschlagen: {details}'**
  String errLoginFailed(String details);

  /// No description provided for @err401.
  ///
  /// In de, this message translates to:
  /// **'{service} hat die Anmeldung nicht akzeptiert. Bitte in den Einstellungen trennen und neu verbinden.'**
  String err401(String service);

  /// No description provided for @err403Spotify.
  ///
  /// In de, this message translates to:
  /// **'Spotify verweigert den Zugriff. Dein Spotify-Konto muss in der Entwickler-App unter „User Management“ eingetragen sein, und der App-Besitzer braucht Spotify Premium.'**
  String get err403Spotify;

  /// No description provided for @err403.
  ///
  /// In de, this message translates to:
  /// **'{service} verweigert den Zugriff. Prüfe im Entwicklerportal, ob alle nötigen Berechtigungen (Scopes) aktiviert sind, und verbinde dich danach neu.'**
  String err403(String service);

  /// No description provided for @err404.
  ///
  /// In de, this message translates to:
  /// **'{service} kennt den angefragten Eintrag nicht (mehr).'**
  String err404(String service);

  /// No description provided for @err429.
  ///
  /// In de, this message translates to:
  /// **'{service} meldet zu viele Anfragen. Bitte in ein paar Minuten noch einmal versuchen.'**
  String err429(String service);

  /// No description provided for @err5xx.
  ///
  /// In de, this message translates to:
  /// **'{service} ist gerade gestört. Bitte später noch einmal versuchen.'**
  String err5xx(String service);

  /// No description provided for @errHttp.
  ///
  /// In de, this message translates to:
  /// **'{service} antwortet mit einem Fehler (HTTP {status}).'**
  String errHttp(String service, int status);

  /// No description provided for @errPortInUse.
  ///
  /// In de, this message translates to:
  /// **'Der Anmelde-Port ist belegt. Läuft MusicHub zweimal oder eine Anmeldung noch im Hintergrund? Warte kurz oder starte MusicHub neu.'**
  String get errPortInUse;

  /// No description provided for @errOffline.
  ///
  /// In de, this message translates to:
  /// **'Keine Verbindung zum Internet oder zum Dienst. Prüfe deine Internetverbindung.'**
  String get errOffline;

  /// No description provided for @errTls.
  ///
  /// In de, this message translates to:
  /// **'Die sichere Verbindung ist fehlgeschlagen. Stimmen Datum und Uhrzeit des Computers?'**
  String get errTls;

  /// No description provided for @errTimeout.
  ///
  /// In de, this message translates to:
  /// **'{service} antwortet nicht. Bitte später noch einmal versuchen.'**
  String errTimeout(String service);

  /// No description provided for @errHttpException.
  ///
  /// In de, this message translates to:
  /// **'Keine Verbindung zum Dienst: {details}'**
  String errHttpException(String details);

  /// No description provided for @errUnexpected.
  ///
  /// In de, this message translates to:
  /// **'Unerwarteter Fehler: {details}'**
  String errUnexpected(String details);

  /// No description provided for @lastfmErrKey.
  ///
  /// In de, this message translates to:
  /// **'Der API-Key ist ungültig oder gesperrt.'**
  String get lastfmErrKey;

  /// No description provided for @lastfmErrUser.
  ///
  /// In de, this message translates to:
  /// **'Diesen Last.fm-Nutzer gibt es nicht.'**
  String get lastfmErrUser;

  /// No description provided for @lastfmErrHidden.
  ///
  /// In de, this message translates to:
  /// **'Das Last.fm-Profil verbirgt die Hörhistorie. In Last.fm unter Einstellungen → Datenschutz „Hörhistorie verbergen“ ausschalten und erneut versuchen.'**
  String get lastfmErrHidden;

  /// No description provided for @lastfmErrRate.
  ///
  /// In de, this message translates to:
  /// **'Last.fm bremst gerade (zu viele Anfragen). Bitte später erneut versuchen.'**
  String get lastfmErrRate;

  /// No description provided for @lastfmErrOther.
  ///
  /// In de, this message translates to:
  /// **'Last.fm meldet: {message}'**
  String lastfmErrOther(String message);

  /// No description provided for @exportNoPath.
  ///
  /// In de, this message translates to:
  /// **'Kein Dateipfad angegeben'**
  String get exportNoPath;

  /// No description provided for @exportReading.
  ///
  /// In de, this message translates to:
  /// **'Datenexport wird gelesen …'**
  String get exportReading;

  /// No description provided for @exportNoLibrary.
  ///
  /// In de, this message translates to:
  /// **'Keine Bibliotheksdaten gefunden. Erwartet wird der Export „Kontodaten“ (enthält YourLibrary.json und Playlist*.json).'**
  String get exportNoLibrary;

  /// No description provided for @progressFavorites.
  ///
  /// In de, this message translates to:
  /// **'Lieblingssongs: {done} von {total}'**
  String progressFavorites(int done, int total);

  /// No description provided for @progressPlaylist.
  ///
  /// In de, this message translates to:
  /// **'Playlist: {name}'**
  String progressPlaylist(String name);

  /// No description provided for @exportDone.
  ///
  /// In de, this message translates to:
  /// **'Datenexport importiert'**
  String get exportDone;

  /// No description provided for @exportBadZip.
  ///
  /// In de, this message translates to:
  /// **'Die Datei ist kein gültiges ZIP-Archiv oder leer.'**
  String get exportBadZip;

  /// No description provided for @historyNoFile.
  ///
  /// In de, this message translates to:
  /// **'Keine Datei angegeben'**
  String get historyNoFile;

  /// No description provided for @historyReading.
  ///
  /// In de, this message translates to:
  /// **'Hörhistorie wird gelesen …'**
  String get historyReading;

  /// No description provided for @historyNotFound.
  ///
  /// In de, this message translates to:
  /// **'Keine Hörhistorie gefunden. Erwartet werden Dateien wie „Streaming_History_Audio_….json“, „endsong_….json“ oder „StreamingHistory….json“.'**
  String get historyNotFound;

  /// No description provided for @progressPlays.
  ///
  /// In de, this message translates to:
  /// **'Wiedergaben: {done} von {total}'**
  String progressPlays(int done, int total);

  /// No description provided for @progressLinking.
  ///
  /// In de, this message translates to:
  /// **'Songs zuordnen …'**
  String get progressLinking;

  /// No description provided for @historyDone.
  ///
  /// In de, this message translates to:
  /// **'Hörhistorie importiert'**
  String get historyDone;

  /// No description provided for @historyBadZip.
  ///
  /// In de, this message translates to:
  /// **'Die Datei ist kein gültiges ZIP-Archiv.'**
  String get historyBadZip;

  /// No description provided for @historyBadJson.
  ///
  /// In de, this message translates to:
  /// **'{name} ist keine gültige JSON-Datei.'**
  String historyBadJson(String name);

  /// No description provided for @progressSavedAlbums.
  ///
  /// In de, this message translates to:
  /// **'Gespeicherte Alben …'**
  String get progressSavedAlbums;

  /// No description provided for @progressFollowedArtists.
  ///
  /// In de, this message translates to:
  /// **'Gefolgte Künstler …'**
  String get progressFollowedArtists;

  /// No description provided for @progressListingPlaylists.
  ///
  /// In de, this message translates to:
  /// **'Playlists werden aufgelistet …'**
  String get progressListingPlaylists;

  /// No description provided for @progressPlaylistOf.
  ///
  /// In de, this message translates to:
  /// **'Playlist {index}/{total}: {name}'**
  String progressPlaylistOf(int index, int total, String name);

  /// No description provided for @progressTidalFavorites.
  ///
  /// In de, this message translates to:
  /// **'Tidal-Favoriten werden gelesen …'**
  String get progressTidalFavorites;

  /// No description provided for @progressFavoriteAlbums.
  ///
  /// In de, this message translates to:
  /// **'Favoriten-Alben …'**
  String get progressFavoriteAlbums;

  /// No description provided for @progressFavoriteArtists.
  ///
  /// In de, this message translates to:
  /// **'Favoriten-Künstler …'**
  String get progressFavoriteArtists;

  /// No description provided for @progressNewSongs.
  ///
  /// In de, this message translates to:
  /// **'{label}: {done} von {total} neuen Songs'**
  String progressNewSongs(String label, int done, int total);

  /// No description provided for @progressFavoriteSongs.
  ///
  /// In de, this message translates to:
  /// **'Favoriten-Songs'**
  String get progressFavoriteSongs;

  /// No description provided for @progressLastfmAll.
  ///
  /// In de, this message translates to:
  /// **'Last.fm: gesamte Historie wird geladen …'**
  String get progressLastfmAll;

  /// No description provided for @progressLastfmNew.
  ///
  /// In de, this message translates to:
  /// **'Last.fm: neue Scrobbles …'**
  String get progressLastfmNew;

  /// No description provided for @progressLastfmPage.
  ///
  /// In de, this message translates to:
  /// **'Last.fm: Seite {page} von {total} ({added} neu)'**
  String progressLastfmPage(int page, int total, int added);

  /// No description provided for @lastfmImported.
  ///
  /// In de, this message translates to:
  /// **'Last.fm importiert'**
  String get lastfmImported;

  /// No description provided for @progressDurations.
  ///
  /// In de, this message translates to:
  /// **'Songdauer von Last.fm: {done} von {total}'**
  String progressDurations(int done, int total);

  /// No description provided for @durationsLoaded.
  ///
  /// In de, this message translates to:
  /// **'Songdauer geladen'**
  String get durationsLoaded;

  /// No description provided for @progressMatchPrepare.
  ///
  /// In de, this message translates to:
  /// **'Abgleich mit {service} wird vorbereitet …'**
  String progressMatchPrepare(String service);

  /// No description provided for @progressMatch.
  ///
  /// In de, this message translates to:
  /// **'Abgleich mit {service}: {done} / {total}'**
  String progressMatch(String service, int done, int total);

  /// No description provided for @progressComparing.
  ///
  /// In de, this message translates to:
  /// **'Vergleiche …'**
  String get progressComparing;

  /// No description provided for @progressCreatingPlaylist.
  ///
  /// In de, this message translates to:
  /// **'Lege Playlist in {service} an …'**
  String progressCreatingPlaylist(String service);

  /// No description provided for @progressTransferring.
  ///
  /// In de, this message translates to:
  /// **'Übertrage ({step}/{total}) …'**
  String progressTransferring(int step, int total);

  /// No description provided for @progressVerifying.
  ///
  /// In de, this message translates to:
  /// **'Prüfe Ergebnis …'**
  String get progressVerifying;

  /// No description provided for @syncLogCreated.
  ///
  /// In de, this message translates to:
  /// **'Playlist angelegt'**
  String get syncLogCreated;

  /// No description provided for @syncLogMoved.
  ///
  /// In de, this message translates to:
  /// **'{count} verschoben'**
  String syncLogMoved(int count);

  /// No description provided for @syncLogAdopted.
  ///
  /// In de, this message translates to:
  /// **'{count} externe Änderung(en) übernommen'**
  String syncLogAdopted(int count);

  /// No description provided for @syncLogNotVerified.
  ///
  /// In de, this message translates to:
  /// **'Stand im Dienst weicht vom Soll ab – beim nächsten Sync wird neu verglichen'**
  String get syncLogNotVerified;

  /// No description provided for @undoAdoptedFrom.
  ///
  /// In de, this message translates to:
  /// **'Änderungen aus {service} übernommen'**
  String undoAdoptedFrom(String service);

  /// No description provided for @undoPlaylistCreated.
  ///
  /// In de, this message translates to:
  /// **'Playlist „{name}“ angelegt'**
  String undoPlaylistCreated(String name);

  /// No description provided for @undoPlaylistRenamed.
  ///
  /// In de, this message translates to:
  /// **'Playlist umbenannt'**
  String get undoPlaylistRenamed;

  /// No description provided for @undoPlaylistDeleted.
  ///
  /// In de, this message translates to:
  /// **'Playlist gelöscht'**
  String get undoPlaylistDeleted;

  /// No description provided for @undoPlaylistCopied.
  ///
  /// In de, this message translates to:
  /// **'Playlist kopiert'**
  String get undoPlaylistCopied;

  /// No description provided for @undoSongsAdded.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Song hinzugefügt} other{{count} Songs hinzugefügt}}'**
  String undoSongsAdded(int count);

  /// No description provided for @undoSongsRemoved.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Song entfernt} other{{count} Songs entfernt}}'**
  String undoSongsRemoved(int count);

  /// No description provided for @undoSongMoved.
  ///
  /// In de, this message translates to:
  /// **'Song verschoben'**
  String get undoSongMoved;

  /// No description provided for @undoFolderCreated.
  ///
  /// In de, this message translates to:
  /// **'Ordner „{name}“ angelegt'**
  String undoFolderCreated(String name);

  /// No description provided for @undoFolderRenamed.
  ///
  /// In de, this message translates to:
  /// **'Ordner umbenannt'**
  String get undoFolderRenamed;

  /// No description provided for @undoFolderDeleted.
  ///
  /// In de, this message translates to:
  /// **'Ordner gelöscht'**
  String get undoFolderDeleted;

  /// No description provided for @undoPlaylistMoved.
  ///
  /// In de, this message translates to:
  /// **'Playlist verschoben'**
  String get undoPlaylistMoved;

  /// No description provided for @undoTagCreated.
  ///
  /// In de, this message translates to:
  /// **'Tag „{name}“ angelegt'**
  String undoTagCreated(String name);

  /// No description provided for @undoTagRenamed.
  ///
  /// In de, this message translates to:
  /// **'Tag umbenannt'**
  String get undoTagRenamed;

  /// No description provided for @undoTagDeleted.
  ///
  /// In de, this message translates to:
  /// **'Tag gelöscht'**
  String get undoTagDeleted;

  /// No description provided for @undoTagAssigned.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Tag vergeben} other{Tag an {count} Songs vergeben}}'**
  String undoTagAssigned(int count);

  /// No description provided for @undoTagRemoved.
  ///
  /// In de, this message translates to:
  /// **'{count, plural, =1{Tag entfernt} other{Tag von {count} Songs entfernt}}'**
  String undoTagRemoved(int count);

  /// No description provided for @dupReasonMatch.
  ///
  /// In de, this message translates to:
  /// **'Zuordnung beim Abgleich'**
  String get dupReasonMatch;

  /// No description provided for @dupReasonIsrc.
  ///
  /// In de, this message translates to:
  /// **'gleiche ISRC'**
  String get dupReasonIsrc;

  /// No description provided for @dupReasonTitleArtist.
  ///
  /// In de, this message translates to:
  /// **'gleicher Titel und Künstler'**
  String get dupReasonTitleArtist;

  /// No description provided for @undoSongsMerged.
  ///
  /// In de, this message translates to:
  /// **'Songs zusammengeführt'**
  String get undoSongsMerged;

  /// No description provided for @undoSongSplit.
  ///
  /// In de, this message translates to:
  /// **'Song aufgeteilt'**
  String get undoSongSplit;

  /// No description provided for @spotifyClientIdHint.
  ///
  /// In de, this message translates to:
  /// **'Eine Spotify-Client-ID besteht aus 32 Zeichen (0–9, a–f).'**
  String get spotifyClientIdHint;

  /// No description provided for @tidalClientIdHint.
  ///
  /// In de, this message translates to:
  /// **'Die Client-ID findest du im Tidal-Developer-Portal unter deiner App (8–64 Zeichen).'**
  String get tidalClientIdHint;

  /// No description provided for @browserLoginSuccess.
  ///
  /// In de, this message translates to:
  /// **'Anmeldung erfolgreich'**
  String get browserLoginSuccess;

  /// No description provided for @browserLoginClose.
  ///
  /// In de, this message translates to:
  /// **'Du kannst dieses Fenster schließen und zu MusicHub zurückkehren.'**
  String get browserLoginClose;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['de', 'en'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
