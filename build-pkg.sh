#!/bin/bash
set -e
cd "$(dirname "$0")"
VERSION=1.0
ID=com.builder29.alluninstaller
WORK=$(mktemp -d)
trap 'rm -rf "$WORK"' EXIT
export COPYFILE_DISABLE=1

APP="$WORK/payload/AllUninstaller.app"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$WORK/icon.iconset" "$WORK/scripts"

for ARCH in arm64 x86_64; do
  xcrun swiftc -O -gnone -swift-version 5 -parse-as-library -module-name AllUninstaller \
    -target $ARCH-apple-macos14.0 Sources/*.swift -o "$WORK/bin-$ARCH"
done
lipo -create "$WORK/bin-arm64" "$WORK/bin-x86_64" -output "$APP/Contents/MacOS/AllUninstaller"
strip -x "$APP/Contents/MacOS/AllUninstaller"

for S in 16 32 128 256 512; do
  sips -z $S $S Resources/icon.png --out "$WORK/icon.iconset/icon_${S}x${S}.png" >/dev/null
  sips -z $((S*2)) $((S*2)) Resources/icon.png --out "$WORK/icon.iconset/icon_${S}x${S}@2x.png" >/dev/null
done
iconutil -c icns "$WORK/icon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"
cp Resources/strings.txt "$APP/Contents/Resources/"

LOCALES=""
for L in en it fr de es pt-PT pt-BR ca nl da sv nb fi pl cs sk sl hr sr hu ro bg el ru uk tr ar he fa hi bn th vi id ms ja ko zh-Hans zh-Hant zh-HK; do
  mkdir -p "$APP/Contents/Resources/$L.lproj"
  : > "$APP/Contents/Resources/$L.lproj/InfoPlist.strings"
  LOCALES="$LOCALES<string>$L</string>"
done

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>AllUninstaller</string>
<key>CFBundleIdentifier</key><string>$ID</string>
<key>CFBundleName</key><string>AllUninstaller</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>$VERSION</string>
<key>CFBundleVersion</key><string>1</string>
<key>CFBundleDevelopmentRegion</key><string>en</string>
<key>CFBundleLocalizations</key><array>$LOCALES</array>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSHumanReadableCopyright</key><string>© Builder29</string>
</dict></plist>
PLIST
xattr -cr "$APP"
codesign --force --sign - "$APP"

cat > "$WORK/scripts/postinstall" <<'POST'
#!/bin/bash
USER_NAME=$(/usr/bin/stat -f %Su /dev/console)
[ "$USER_NAME" = "root" ] && exit 0
USER_ID=$(/usr/bin/id -u "$USER_NAME")
CURRENT=$(/usr/bin/sudo -u "$USER_NAME" /usr/bin/defaults read -g AppleLocale 2>/dev/null | /usr/bin/cut -d@ -f1 | /usr/bin/tr _ -)

CODE=$(/bin/launchctl asuser "$USER_ID" /usr/bin/sudo -u "$USER_NAME" /usr/bin/osascript - "$CURRENT" <<'SCRIPT'
on run argv
  set codes to {"en-US", "en-GB", "en-CA", "en-AU", "en-IN", "it-IT", "it-CH", "fr-FR", "fr-CA", "fr-BE", "fr-CH", "de-DE", "de-AT", "de-CH", "es-ES", "es-MX", "es-AR", "pt-PT", "pt-BR", "ca", "nl-NL", "nl-BE", "da", "sv", "nb", "fi", "pl", "cs", "sk", "sl", "hr", "sr-Cyrl", "hu", "ro", "bg", "el", "ru", "uk", "tr", "ar", "he", "fa", "hi", "bn", "th", "vi", "id", "ms", "ja", "ko", "zh-Hans", "zh-Hant-TW", "zh-Hant-HK"}
  set names to {"English (US)", "English (UK)", "English (Canada)", "English (Australia)", "English (India)", "Italiano (Italia)", "Italiano (Svizzera)", "Français (France)", "Français (Canada)", "Français (Belgique)", "Français (Suisse)", "Deutsch (Deutschland)", "Deutsch (Österreich)", "Deutsch (Schweiz)", "Español (España)", "Español (México)", "Español (Argentina)", "Português (Portugal)", "Português (Brasil)", "Català", "Nederlands (Nederland)", "Nederlands (België)", "Dansk", "Svenska", "Norsk bokmål", "Suomi", "Polski", "Čeština", "Slovenčina", "Slovenščina", "Hrvatski", "Српски", "Magyar", "Română", "Български", "Ελληνικά", "Русский", "Українська", "Türkçe", "العربية", "עברית", "فارسی", "हिन्दी", "বাংলা", "ไทย", "Tiếng Việt", "Bahasa Indonesia", "Bahasa Melayu", "日本語", "한국어", "简体中文", "繁體中文（台灣）", "繁體中文（香港）"}
  set wanted to item 1 of argv
  set preselected to item 1 of names
  repeat with i from 1 to count of codes
    if item i of codes is wanted or wanted starts with ((item i of codes) & "-") then
      set preselected to item i of names
      exit repeat
    end if
  end repeat
  tell me to activate
  set picked to choose from list names with title "AllUninstaller" with prompt "Language / Lingua / Langue / Idioma:" default items {preselected}
  if picked is false then return ""
  repeat with i from 1 to count of names
    if item i of names is (item 1 of picked) then return item i of codes
  end repeat
  return ""
end run
SCRIPT
)

PREF=/Library/Preferences/com.builder29.alluninstaller.language
if [ -n "$CODE" ]; then
  /usr/bin/defaults write "$PREF" AULanguage "$CODE"
  /bin/chmod 644 "$PREF.plist"
  /usr/bin/sudo -u "$USER_NAME" /usr/bin/defaults write com.builder29.alluninstaller AppleLanguages -array "$CODE"
else
  /bin/rm -f "$PREF.plist"
fi
exit 0
POST
chmod +x "$WORK/scripts/postinstall"

pkgbuild --analyze --root "$WORK/payload" "$WORK/component.plist" >/dev/null
plutil -replace 0.BundleIsRelocatable -bool NO "$WORK/component.plist"
pkgbuild --root "$WORK/payload" --component-plist "$WORK/component.plist" --scripts "$WORK/scripts" \
  --identifier $ID --version $VERSION --install-location /Applications "$WORK/component.pkg" >/dev/null

DEST="$PWD/dist"
mkdir -p "$DEST"
productbuild --synthesize --package "$WORK/component.pkg" "$WORK/distribution.xml" >/dev/null
perl -pi -e 's|(<installer-gui-script[^>]*>)|$1\n    <title>AllUninstaller</title>|' "$WORK/distribution.xml"
grep -q "<title>AllUninstaller</title>" "$WORK/distribution.xml"
productbuild --distribution "$WORK/distribution.xml" --package-path "$WORK" "$DEST/AllUninstaller-$VERSION.pkg" >/dev/null
echo "Done: $DEST/AllUninstaller-$VERSION.pkg"
open "$DEST"
