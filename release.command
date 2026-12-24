#!/bin/bash
# Release build Desítcy → dist/Desitca.dmg. Log: release.log
# Jméno souboru je bez verze, aby odkaz releases/latest/download/Desitca.dmg na webu platil pořád.
cd "$(dirname "$0")"
exec > release.log 2>&1
export PATH="/opt/homebrew/bin:/usr/local/bin:$PATH"
echo "START $(date)"
# Vydává se jen čistý, commitnutý stav větve main.
if [ "$(git rev-parse --abbrev-ref HEAD)" != "main" ] || [ -n "$(git status --porcelain)" ]; then
  echo "ZASTAVENO: vydávej z větve main bez necommitnutých změn."; git status -sb
  echo "EXIT 1"; echo "DONE"; exit 0
fi
echo "== Xcode =="
mdfind "kMDItemCFBundleIdentifier == 'com.apple.dt.Xcode'"
DEV=""
while IFS= read -r x; do
  case "$x" in *[Bb]eta*) ;; *) [ -d "$x/Contents/Developer" ] && { DEV="$x/Contents/Developer"; break; } ;; esac
done < <(mdfind "kMDItemCFBundleIdentifier == 'com.apple.dt.Xcode'")
[ -z "$DEV" ] && DEV=$(xcode-select -p)
export DEVELOPER_DIR="$DEV"; echo "DEVELOPER_DIR=$DEV"
xcodebuild -version
echo "== Identity =="
security find-identity -v -p codesigning
IDENT=$(security find-identity -v -p codesigning | grep "Developer ID Application" | head -1 | sed -E 's/.*"(.*)"/\1/')
echo "DEVELOPER_ID=${IDENT:-none}"
if [ ! -f Desetiprstka/Resources/backupkey.dat ]; then
  echo "CHYBÍ Desetiprstka/Resources/backupkey.dat – bez něj by zálohy nešly obnovit v jiných verzích. Release zastaven."
  echo "EXIT 1"; echo "DONE"; exit 0
fi
rm -rf .build/release dist; mkdir -p dist
if [ -n "$IDENT" ]; then
  SIGN=(CODE_SIGN_STYLE=Manual "CODE_SIGN_IDENTITY=$IDENT" "OTHER_CODE_SIGN_FLAGS=--timestamp" ENABLE_HARDENED_RUNTIME=YES)
else
  SIGN=(CODE_SIGN_STYLE=Manual "CODE_SIGN_IDENTITY=-" DEVELOPMENT_TEAM= ENABLE_HARDENED_RUNTIME=YES)
fi
echo "== Build =="
xcodebuild -project Desetiprstka.xcodeproj -target Desetiprstka -configuration Release \
  SYMROOT="$PWD/.build/release" ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO "${SIGN[@]}" build | tail -30
APP=".build/release/Release/Desítca.app"
[ -d "$APP" ] || { echo "EXIT 1 (app chybí)"; echo DONE; exit 0; }
# Soukromé poznámky nesmí do veřejného .dmg.
if find "$APP" -name "*.md" | grep -q .; then
  echo "ZASTAVENO: v aplikaci jsou poznámky:"; find "$APP" -name "*.md"; echo "EXIT 1"; echo "DONE"; exit 0
fi
VER=$(defaults read "$PWD/$APP/Contents/Info" CFBundleShortVersionString 2>/dev/null || echo 1.0)
echo "VERSION=$VER"; lipo -archs "$APP/Contents/MacOS/Desetiprstka"
codesign -dv --verbose=2 "$APP" 2>&1 | grep -E "Authority|Signature|TeamIdentifier|Runtime|flags"
codesign --verify --deep --strict "$APP" && echo "VERIFY OK"
echo "== DMG =="
ROOT=dist/dmgroot; mkdir -p "$ROOT"; cp -R "$APP" "$ROOT/"; ln -s /Applications "$ROOT/Applications"
DMG="dist/Desitca.dmg"
hdiutil create -volname "Desítca $VER" -srcfolder "$ROOT" -ov -format UDZO "$DMG"
rm -rf "$ROOT"
[ -n "$IDENT" ] && codesign --timestamp -s "$IDENT" "$DMG"
echo "== Notarizace =="
# Přihlašovací údaje v Klíčence (jednou ručně):
#   xcrun notarytool store-credentials "$NOTARY_PROFILE" --apple-id <apple-id> --team-id <team-id>
NOTARY_PROFILE="${NOTARY_PROFILE:-desitca-notary}"
NOTARIZED=0
if [ -z "$IDENT" ]; then
  echo "NOTARY_SKIPPED (chybí certifikát Developer ID Application)"
elif ! xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1; then
  echo "NOTARY_NO_PROFILE – v Klíčence chybí profil '$NOTARY_PROFILE'. Release zastaven."
  echo "EXIT 1"; echo "DONE"; exit 0
elif xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait 2>&1 | tee dist/notary.log \
     | grep -q "status: Accepted"; then
  xcrun stapler staple "$DMG" && xcrun stapler validate "$DMG" && NOTARIZED=1
fi
if [ -n "$IDENT" ] && [ "$NOTARIZED" != 1 ]; then
  SUB=$(grep -m1 -E "^\s*id:" dist/notary.log | awk '{print $2}')
  echo "NOTARY_FAILED – detail: xcrun notarytool log ${SUB:-<id>} --keychain-profile $NOTARY_PROFILE"
  echo "Release zastaven, nic se nenahrálo."
  echo "EXIT 1"; echo "DONE"; exit 0
fi
echo "NOTARIZED=$NOTARIZED"
ls -la dist; shasum -a 256 "$DMG"
spctl -a -vv -t install "$DMG" 2>&1
echo "== Git =="
if [ -d .git ] && [ "$(git rev-list --count HEAD 2>/dev/null)" = "1" ] && git log -1 --format=%s | grep -q "Initial Commit"; then
  mv .git ".git-xcode-old-$(date +%s)"; echo "stará Xcode historie odložena"
fi
[ -d .git ] || git init -b main
if [ -z "$(git config user.name)" ]; then echo "NO_GIT_IDENTITY"; else
  git log --oneline | head -3
fi
echo "== GitHub =="
if [ "$NOTARIZED" = 1 ]; then
  NOTES="Stáhni Desitca.dmg a přetáhni aplikaci do složky Aplikace. Aplikace je podepsaná a notarizovaná Applem."
else
  NOTES="Stáhni Desitca.dmg, přetáhni aplikaci do složky Aplikace a při prvním spuštění povol ji v Nastavení systému → Soukromí a zabezpečení → Přesto otevřít."
fi
if ! command -v gh >/dev/null; then echo "GH_MISSING"
elif ! gh auth status; then echo "GH_NOAUTH"
else
  git remote get-url origin >/dev/null 2>&1 || gh repo create Desetiprstka --public --source=. --remote=origin \
    --description "Česká macOS aplikace pro výuku psaní všemi deseti"
  git push -u origin main && echo "PUSH OK"
  gh release view "v$VER" >/dev/null 2>&1 || gh release create "v$VER" "$DMG" --title "Desítca $VER" \
    --notes "$NOTES"
  gh repo view --json url -q .url
fi
echo "EXIT 0"; echo "DONE"
