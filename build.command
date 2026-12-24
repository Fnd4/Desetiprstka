#!/bin/bash
# Build Desetiprstka (Debug) a volitelně spuštění. Log: build.log
cd "$(dirname "$0")"
mkdir .buildlock 2>/dev/null || exit 0
trap 'rmdir .buildlock' EXIT
LOG="build.log"
echo "START $(date)" > "$LOG"
# Stabilní Xcode má přednost před betou.
XCODE_APP=$(mdfind "kMDItemCFBundleIdentifier == 'com.apple.dt.Xcode'" | grep -vi beta | head -1)
for d in "$XCODE_APP" /Applications/Xcode-beta.app /Applications/Xcode.app; do
  if [ -n "$d" ] && [ -d "$d/Contents/Developer" ]; then export DEVELOPER_DIR="$d/Contents/Developer"; break; fi
done
echo "DEVELOPER_DIR=$DEVELOPER_DIR" >> "$LOG"
# Běžící instanci ukončíme – přepis binárky za běhu by ji shodil.
pkill -x Desetiprstka 2>/dev/null; sleep 1
if [ -f .clean ]; then rm -rf .build .clean; echo "CLEAN" >> "$LOG"; fi
# Volitelně jen testy: touch .run-tests
if [ -f .run-tests ]; then
  rm -f .run-tests
  xcodebuild test -project Desetiprstka.xcodeproj -scheme Desetiprstka -destination 'platform=macOS' \
    -derivedDataPath "$PWD/.build/tests" >> "$LOG" 2>&1
  echo "TESTS EXIT $?" >> "$LOG"; echo "DONE" >> "$LOG"; exit 0
fi
xcodebuild -project Desetiprstka.xcodeproj -target Desetiprstka -configuration Debug \
  SYMROOT="$PWD/.build" build >> "$LOG" 2>&1
STATUS=$?
echo "EXIT $STATUS" >> "$LOG"
# Volitelný lokální hook (např. přepnutí jazyka pro test), není v gitu.
[ -x .hooks.sh ] && ./.hooks.sh >> "$LOG" 2>&1
if [ $STATUS -eq 0 ] && [ -f .run-after-build ]; then
  # .launch-args (není v gitu): např. „--zkusebni-data“ pro testování bez zápisu do skutečného postupu.
  open "$PWD/.build/Debug/Desítca.app" --args $(cat .launch-args 2>/dev/null)
  echo "LAUNCHED" >> "$LOG"
fi
echo "DONE" >> "$LOG"
exit 0
