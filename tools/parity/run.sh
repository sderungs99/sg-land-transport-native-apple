#!/bin/sh
# Runs recorded DataMall responses, with a fixed clock, through the Flutter and the Swift code and compares the results.
#
# Usage: run.sh RECORDED_DIR FLUTTER_CLONE SIMULATOR_ID
# RECORDED_DIR comes from record_reference_data.py and record_arrivals.py.
# FLUTTER_CLONE is a throwaway copy with generated code. In next_bus_model.dart, DateTime.now() must be clock.now().
set -eu
recorded=$1 flutter=$2 simulator=$3
here=$(cd "$(dirname "$0")" && pwd)

python3 "$here/make_plan.py" "$recorded"
mkdir -p "$flutter/test/parity"
cp "$here/parity_test.dart" "$flutter/test/parity/"
(cd "$flutter" && FIXTURES=$recorded OUT=$recorded/dart.json \
  flutter test --no-pub --dart-define=LTA_DATAMALL_API_KEY=test test/parity/parity_test.dart) >"$recorded/dart.log" 2>&1 &
dart=$!
TEST_RUNNER_PARITY_RECORDED=$recorded xcodebuild test -quiet -project "$here/../../src/SGLandTransport.xcodeproj" -scheme SGLandTransport \
  -destination "id=$simulator" -derivedDataPath "$recorded/build" -only-testing:SGLandTransportTests/ParityDump
wait $dart
python3 "$here/compare.py" "$recorded"
