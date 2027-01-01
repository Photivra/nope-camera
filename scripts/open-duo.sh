#!/usr/bin/env bash
# This branch only: opens the booted iPhone Duo Simulator with Device Hub's Open button.
set -uo pipefail
out=$1
xcode=${DEVELOPER_DIR%/Contents/Developer}
found=$(find "$xcode/Contents" -maxdepth 5 -name "*.app" -not -path "*/Platforms/*" 2>/dev/null)
echo "$found"
hub=$(grep -iE "/(device ?hub|simulator)\.app$" <<<"$found" | head -1)
name=$(basename "$hub" .app)
echo "Opening $name: $hub"
[[ -n $hub ]] || exit 0
open -a "$hub"
sleep 20
dump() {
  osascript -e 'on run argv
    tell application "System Events" to tell (first process whose frontmost is true)
      set out to name & linefeed
      repeat with w in windows
        set out to out & "window " & name of w & linefeed
        repeat with e in (entire contents of w)
          try
            set out to out & (role of e) & " | " & (name of e as text) & " | " & (description of e as text) & linefeed
          end try
        end repeat
      end repeat
      return out
    end tell
  end run' 2>&1 | sort | uniq -c | head -120
}
osascript -e "tell application \"$name\" to activate" || true
sleep 3
screencapture -x "$out/hub-before.png" || true
dump | tee "$out/hub-elements.txt"
osascript -e 'tell application "System Events" to tell (first process whose frontmost is true)
  repeat with w in windows
    repeat with e in (entire contents of w)
      try
        if (role of e) is in {"AXButton", "AXRadioButton", "AXMenuButton", "AXCheckBox"} then
          if (name of e as text) is "Open" or (description of e as text) is "Open" then
            click e
            return "clicked Open"
          end if
        end if
      end try
    end repeat
  end repeat
  return "no Open button"
end tell' 2>&1
osascript -e 'tell application "System Events" to tell (first process whose frontmost is true) to get name of every menu item of every menu of every menu bar item of menu bar 1' 2>&1 | head -40
sleep 10
screencapture -x "$out/hub-after.png" || true
