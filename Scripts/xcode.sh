#!/bin/zsh
# Makes a real Xcode project from Project.json and opens it, or runs the tests.
#   Scripts/xcode.sh          open in Xcode (press Cmd-U to test)
#   Scripts/xcode.sh test     run every test in the terminal
# Needs XcodeGen: brew install xcodegen
set -e
cd "$(dirname "$0")/.."
xcodegen generate --spec Project.json --quiet
if [[ "$1" == "test" ]]; then
  xcodebuild test -project Project.xcodeproj -scheme Dipwise -destination "${2:-platform=iOS Simulator,name=iPhone 17}" -derivedDataPath .xcode-build CODE_SIGNING_ALLOWED=NO | grep -E "Test (Case|case|run|Suite)|✔|✘|◇|error:|\*\* TEST" || true
else
  open Project.xcodeproj
fi
