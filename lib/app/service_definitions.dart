import '../services/spotify/spotify_api.dart';
import '../services/tidal/tidal_api.dart';
import 'service_connection.dart';

final spotifyDefinition = ServiceDefinition(
  id: SpotifyConfig.service,
  label: 'Spotify',
  apiBase: SpotifyConfig.apiBase,
  oauth: SpotifyConfig.oauth,
  isValidClientId: SpotifyConfig.isValidClientId,
  clientIdHint: (l) => l.spotifyClientIdHint,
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
  clientIdHint: (l) => l.tidalClientIdHint,
  defaultHeaders: TidalConfig.headers,
  loadUserName: (client) async {
    final me = await TidalApi(client).me();
    return me.username ?? me.id;
  },
);
