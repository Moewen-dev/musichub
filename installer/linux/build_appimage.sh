#!/usr/bin/env bash
# Baut MusicHub für Linux: tar.gz und AppImage (Pflichtenheft Kap. 11).
# Muss auf Linux laufen (x86_64), mit Flutter und den Linux-Build-Paketen
# (clang, cmake, ninja-build, pkg-config, libgtk-3-dev, libsecret-1-dev).
#
#   installer/linux/build_appimage.sh [UPDATE_URL]
#
# appimagetool wird bei Bedarf nach build/tools/ geladen.
set -euo pipefail
cd "$(dirname "$0")/../.."

UPDATE_URL="${1:-}"
VERSION="$(sed -n 's/^version:[[:space:]]*\([^+[:space:]]*\).*/\1/p' pubspec.yaml | head -1)"
echo "MusicHub $VERSION"

DEFINES=(--dart-define=MUSICHUB_VERSION="$VERSION")
[ -n "$UPDATE_URL" ] && DEFINES+=(--dart-define=MUSICHUB_UPDATE_URL="$UPDATE_URL")
flutter build linux --release "${DEFINES[@]}"

BUNDLE=build/linux/x64/release/bundle
DIST=dist
mkdir -p "$DIST"

tar -czf "$DIST/MusicHub-$VERSION-Linux-x86_64.tar.gz" -C "$BUNDLE" .

APPDIR=build/MusicHub.AppDir
rm -rf "$APPDIR"
mkdir -p "$APPDIR/usr/bin"
cp -r "$BUNDLE"/. "$APPDIR/usr/bin/"
cp android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png "$APPDIR/musichub.png"

cat > "$APPDIR/musichub.desktop" <<EOF
[Desktop Entry]
Type=Application
Name=MusicHub
Comment=Musik aus Spotify und Tidal an einem Ort
Exec=musichub
Icon=musichub
Categories=AudioVideo;Audio;
Terminal=false
EOF

cat > "$APPDIR/AppRun" <<'EOF'
#!/bin/sh
HERE="$(dirname "$(readlink -f "$0")")"
exec "$HERE/usr/bin/musichub" "$@"
EOF
chmod +x "$APPDIR/AppRun"

TOOL=build/tools/appimagetool-x86_64.AppImage
if [ ! -x "$TOOL" ]; then
  mkdir -p build/tools
  curl -fL -o "$TOOL" https://github.com/AppImage/appimagetool/releases/download/continuous/appimagetool-x86_64.AppImage
  chmod +x "$TOOL"
fi
ARCH=x86_64 "$TOOL" "$APPDIR" "$DIST/MusicHub-$VERSION-x86_64.AppImage"

echo "Fertig: $DIST/"
echo "Hinweis: Für die Anmeldungen braucht das Zielsystem einen Schlüsselspeicher (gnome-keyring/KWallet)."
echo "Fehlt er, fragt MusicHub stattdessen nach einem Passwort."
