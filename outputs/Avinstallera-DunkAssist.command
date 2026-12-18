#!/bin/bash
set -euo pipefail

APP_PATH=""
for candidate in "/Applications/DunkAssist.app" "$HOME/Applications/DunkAssist.app"; do
  if [[ -d "$candidate" ]]; then APP_PATH="$candidate"; break; fi
done
if [[ -z "$APP_PATH" ]]; then
  APP_PATH="$(/usr/bin/osascript <<'APPLESCRIPT'
try
  set chosenApp to choose file with prompt "Välj DunkAssist.app som ska avinstalleras" of type {"app"}
  POSIX path of chosenApp
on error number -128
  return ""
end try
APPLESCRIPT
)"
fi
if [[ -z "$APP_PATH" || ! -d "$APP_PATH" ]]; then exit 0; fi

CHOICE="$(/usr/bin/osascript <<'APPLESCRIPT'
set answer to button returned of (display dialog "DunkAssist flyttas till papperskorgen. Vill du behålla dina sparade makron?" buttons {"Avbryt", "Ta bort allt", "Behåll makron"} default button "Behåll makron" cancel button "Avbryt")
return answer
APPLESCRIPT
)" || exit 0
if [[ "$CHOICE" == "Avbryt" ]]; then exit 0; fi
/usr/bin/osascript -e 'tell application "DunkAssist" to quit' >/dev/null 2>&1 || true
sleep 2
/usr/bin/osascript - "$APP_PATH" <<'APPLESCRIPT'
on run argv
  set targetApp to POSIX file (item 1 of argv) as alias
  tell application "Finder" to delete targetApp
end run
APPLESCRIPT
if [[ "$CHOICE" == "Ta bort allt" ]]; then
  /usr/bin/defaults delete com.dunkassist.mac >/dev/null 2>&1 || true
  /bin/rm -f "$HOME/Library/Preferences/com.dunkassist.mac.plist"
fi
