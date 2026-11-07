#!/bin/zsh
# Films each scene of the App Store preview on its own simulator. Needs xcodegen.
#   Scripts/record_preview.sh <simulator id> [de]   (clips go to /tmp/cap, or /tmp/cap-de for German)
cd "$(dirname "$0")/.."
D=$1
LANGUAGE=${2:-en}
OUT=/tmp/cap; [[ $LANGUAGE == de ]] && OUT=/tmp/cap-de
mkdir -p /tmp/cap $OUT
xcodegen generate --spec Project.json --quiet
xcrun simctl boot $D 2>/dev/null; xcrun simctl bootstatus $D -b >/dev/null
xcrun simctl status_bar $D override --time "9:41" --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 --dataNetwork wifi
xcodebuild build-for-testing -project Project.xcodeproj -scheme Dipwise -destination "id=$D" -derivedDataPath .xcode-build CODE_SIGNING_ALLOWED=NO -quiet || exit 1
for scene in home zone smart odds alert flock widgets; do
  rm -f /tmp/cap/go-$scene /tmp/cap/stop-$scene $OUT/clip-$scene.mov
  name="$(print -r -- ${(C)scene})"
  TEST_RUNNER_DIPWISE_VIDEO=1 TEST_RUNNER_DIPWISE_VIDEO_LANGUAGE=$LANGUAGE xcodebuild test-without-building -project Project.xcodeproj -scheme Dipwise -destination "id=$D" -derivedDataPath .xcode-build CODE_SIGNING_ALLOWED=NO -only-testing:DipwiseUITests/AppPreviewTour/test$name > /tmp/cap/run-$scene.log 2>&1 &
  runner=$!
  for i in {1..600}; do [[ -f /tmp/cap/go-$scene ]] && break; sleep 0.2; done
  xcrun simctl io $D recordVideo --codec=h264 --force $OUT/clip-$scene.mov > /dev/null 2>&1 &
  rec=$!
  for i in {1..300}; do [[ -f /tmp/cap/stop-$scene ]] && break; sleep 0.1; done
  kill -INT $rec; wait $rec
  for i in {1..150}; do kill -0 $runner 2>/dev/null || break; sleep 1; done
  kill $runner 2>/dev/null
  echo "$scene: $(ls -la $OUT/clip-$scene.mov | awk '{print $5}') bytes"
done
