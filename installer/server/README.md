# Download-Bereich auf dem vServer

Die Release-Dateien liegen auf deinem vServer, nicht öffentlich (Pflichtenheft Kap. 11).

| Pfad | Schutz | Inhalt |
|---|---|---|
| `/musichub/latest.json` | **offen** | Version, Download-Link, Änderungen. Die App fragt sie beim Start ab und kennt kein Passwort. Steht nichts Geheimes drin. |
| `/musichub/` (alles andere) | Passwort (Basic Auth) | Installer, ZIP, AppImage, tar.gz |

## nginx (Beispiel)

```nginx
location = /musichub/latest.json {
    alias /srv/musichub/latest.json;
    default_type application/json;
    add_header Cache-Control "no-cache";
}

location /musichub/ {
    alias /srv/musichub/;
    auth_basic "MusicHub";
    auth_basic_user_file /etc/nginx/musichub.htpasswd;
    autoindex on;
}
```

Zugang anlegen (ein gemeinsamer Zugang für Freunde & Familie reicht):

```sh
sudo htpasswd -c /etc/nginx/musichub.htpasswd familie
sudo nginx -t && sudo systemctl reload nginx
```

## Neue Version veröffentlichen

1. Version in `pubspec.yaml` erhöhen.
2. Windows: `.\tool\release_windows.ps1 -UpdateUrl https://<server>/musichub/latest.json -DownloadUrl https://<server>/musichub/ -Notes "Was neu ist"`
3. Linux: `installer/linux/build_appimage.sh https://<server>/musichub/latest.json`
4. Dateien aus `dist/` hochladen, `latest.json` **zuletzt** (sonst sehen Nutzer den Hinweis, bevor die Datei da ist).

Die App zeigt den Hinweis einmal pro Version. Mit „Später“ ist er weg, unter Einstellungen → „Version …“ kann man selbst nachsehen.
