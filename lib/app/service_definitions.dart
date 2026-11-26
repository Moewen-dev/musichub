import '../services/spotify/spotify_api.dart';
import '../services/tidal/tidal_api.dart';
import 'service_connection.dart';

final spotifyDefinition = ServiceDefinition(
  id: SpotifyConfig.service,
  label: 'Spotify',
  apiBase: SpotifyConfig.apiBase,
  oauth: SpotifyConfig.oauth,
  isValidClientId: SpotifyConfig.isValidClientId,
  clientIdHint: 'Eine Spotify-Client-ID besteht aus 32 Zeichen (0–9, a–f).',
  loadUserName: (client) async {
    final me = await SpotifyApi(client).me();
    return me.displayName ?? me.id;
  },
);

final tidalDefinition = ServiceDefinition(
  id: TidalConfig.service,
  label: 'Tidal',
  apiBase: TidalConfig.apiBase,
  oauth: TidalConfig.oauth,
  isValidClientId: TidalConfig.isValidClientId,
  clientIdHint: 'Die Client-ID findest du im Tidal-Developer-Portal unter deiner App (8–64 Zeichen).',
  defaultHeaders: TidalConfig.headers,
  loadUserName: (client) async {
    final me = await TidalApi(client).me();
    return me.username ?? me.id;
  },
);
