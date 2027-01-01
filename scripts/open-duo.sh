#!/usr/bin/env bash
# This branch only: opens the booted iPhone Duo Simulator with Device Hub's Open button.
#   open-duo.sh <output folder> <udid> <device name>
set -uo pipefail
out=$1 udid=$2 device=$3
hub=${DEVELOPER_DIR%/Developer}/Applications/DeviceHub.app
caffeinate -dimsu -t 3600 &
open -a "$hub" --args -CurrentDeviceUDID "$udid"
cat >/tmp/hub.applescript <<'A'
on run argv
  set what to item 1 of argv
  set target to ""
  if (count of argv) > 1 then set target to item 2 of argv
  set out to ""
  tell application "System Events"
    if not (exists process "DeviceHub") then return "no process"
    tell process "DeviceHub"
      set frontmost to true
      if what is "menus" then
        repeat with m in menu bar items of menu bar 1
          try
            set out to out & (name of m) & ": " & ((name of menu items of menu 1 of m) as text) & linefeed
          end try
        end repeat
        return out
      end if
      if (count of windows) is 0 then return "no window"
      repeat with w in windows
        set out to out & "WINDOW " & (name of w as text) & linefeed
        repeat with e in (entire contents of w)
          set r to ""
          set n to ""
          set d to ""
          set v to ""
          set h to ""
          try
            set r to role of e as text
          end try
          try
            set n to name of e as text
          end try
          try
            set d to description of e as text
          end try
          try
            set v to value of e as text
          end try
          try
            set h to help of e as text
          end try
          if what is "press" and {n, d, v, h} contains target then
            try
              click e
              return "pressed " & r & " " & n & " | " & d & " | " & v & " | " & h
            on error m
              set out to out & "press failed: " & m & linefeed
            end try
          end if
          set out to out & r & " | " & n & " | " & d & " | " & v & " | " & h & linefeed
        end repeat
      end repeat
      if what is "press" then return "not found: " & target
      return out
    end tell
  end tell
end run
A
hub() { osascript /tmp/hub.applescript "$@" 2>&1; }
for _ in $(seq 24); do
  state=$(hub list | head -1)
  echo "$state"
  [[ $state == WINDOW* ]] && break
  sleep 10
done
screencapture -x "$out/hub-1.png"
echo "--- menus"; hub menus
echo "--- elements"; hub list | sort | uniq -c | head -150
echo "--- device"; hub press "$device"
sleep 15
screencapture -x "$out/hub-2.png"
echo "--- elements with the device"; hub list | sort | uniq -c | head -200
echo "--- open"; hub press Open
sleep 15
screencapture -x "$out/hub-3.png"
exit 0
