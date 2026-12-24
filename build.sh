#!/bin/bash
# Construit « Aero Notch.app » (sans Xcode) et le signe avec le certificat local, ou sans certificat s'il manque.
#   ./build.sh            → version rapide à compiler, pour les essais, dans ./build/
#   ./build.sh --install  → version finale : vérifications, installation dans /Applications, lancement
#   ./build.sh --dmg      → version finale et son installeur, build/Aero-Notch.dmg, sans rien installer
set -euo pipefail
cd "$(dirname "$0")"
APP_NAME="Aero Notch"; BUNDLE_ID="fr.alexismarx.aeronotch"; VERSION="0.9.3"
IDENTITY="${IDENTITY:-Nuuki Cyril Local Signing}"; OUT="build/$APP_NAME.app"
# Sans certificat, l'app marche aussi, mais macOS redemande les autorisations après chaque nouvelle version.
security find-identity -p codesigning | grep -qF "$IDENTITY" || IDENTITY="-"
CONFIG=debug; case "${1:-}" in --install|--dmg) CONFIG=release;; esac

# Les vérifications et l'app se compilent en même temps, chacune dans son dossier.
swift run --scratch-path .build/verif CoreChecks > build-verif.log 2>&1 & CHECKS=$!
swift build -c $CONFIG --product AeroNotch > build-app.log 2>&1 || { grep -E "error" build-app.log | sort -u; wait $CHECKS || true; rm -f build-verif.log; exit 1; }
rm -f build-app.log
wait $CHECKS || { cat build-verif.log; exit 1; }
tail -1 build-verif.log; rm -f build-verif.log

rm -rf "$OUT"; mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp "$(swift build -c $CONFIG --show-bin-path)/AeroNotch" "$OUT/Contents/MacOS/AeroNotch"
clang -dynamiclib -fobjc-arc -O2 -arch arm64 -mmacosx-version-min=26.0 -framework Foundation Assistant/lecture.m -o "$OUT/Contents/Resources/liblecture.dylib"

if [ -f Tools/make-icon.swift ] && { [ ! -f build/AppIcon.icns ] || [ Tools/make-icon.swift -nt build/AppIcon.icns ]; }; then
  rm -rf build/AppIcon.iconset
  swiftc -O Tools/make-icon.swift -o .build/make-icon && .build/make-icon build/AppIcon.iconset
  iconutil -c icns build/AppIcon.iconset -o build/AppIcon.icns
fi
[ -f build/AppIcon.icns ] && cp build/AppIcon.icns "$OUT/Contents/Resources/AppIcon.icns"

cp LICENSE "$OUT/Contents/Resources/LICENSE.txt"

cat > "$OUT/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>AeroNotch</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$(date +%Y%m%d%H%M)</string>
  <key>CFBundleDevelopmentRegion</key><string>fr</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>LSUIElement</key><true/>
  <key>NSAppleEventsUsageDescription</key><string>Aero Notch range tes notes dans l’app Notes, montre la fenêtre de Terminal que tu choisis et ajoute un morceau à tes favoris dans Musique.</string>
  <key>NSBluetoothAlwaysUsageDescription</key><string>Pour allumer ou éteindre le Bluetooth avec un raccourci du trackpad.</string>
  <key>NSLocationUsageDescription</key><string>Apple ne donne le nom du Wi-Fi qu’avec cette autorisation. Aero Notch ne demande jamais ta position.</string>
  <key>NSLocationWhenInUseUsageDescription</key><string>Apple ne donne le nom du Wi-Fi qu’avec cette autorisation. Aero Notch ne demande jamais ta position.</string>
  <key>NSAppTransportSecurity</key><dict>
    <key>NSAllowsLocalNetworking</key><true/>
    <key>NSExceptionDomains</key><dict><key>captive.apple.com</key><dict><key>NSExceptionAllowsInsecureHTTPLoads</key><true/></dict></dict>
  </dict>
  <key>NSHumanReadableCopyright</key><string>© 2026 Alexis Marx. Gratuit, vente interdite (licence MIT + Commons Clause).</string>
</dict></plist>
PLIST
codesign --force --sign "$IDENTITY" "$OUT/Contents/Resources/liblecture.dylib" 2>/dev/null
codesign --force --sign "$IDENTITY" --identifier "$BUNDLE_ID" "$OUT" 2>/dev/null
codesign --verify --strict "$OUT" && echo "signature valide : $OUT"

if [ "${1:-}" = "--dmg" ]; then Tools/installeur/faire.sh; fi

if [ "${1:-}" = "--install" ]; then
  # Seulement celle qui est installée, pas un essai en cours.
  OLD=$(pgrep -f "^/Applications/$APP_NAME.app/Contents/MacOS/AeroNotch" || true); [ -n "$OLD" ] && kill $OLD; sleep 0.5
  rm -rf "/Applications/$APP_NAME.app"; cp -R "$OUT" "/Applications/$APP_NAME.app"; open "/Applications/$APP_NAME.app"
  echo "installée et lancée"
fi
