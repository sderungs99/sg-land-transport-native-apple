#!/bin/sh
# Build phase of the app: puts the LTA DataMall key into the bundle, where DataMallClient reads it.
# The key comes from the file that ci_pre_xcodebuild.sh writes in Xcode Cloud, and from the login keychain everywhere else.
# An archive needs a usable key. Any other build continues without one, and the app then says that it has no key.
set -eu
problem=
if [ -f "$SCRIPT_INPUT_FILE_1" ]; then
    key=$(cat "$SCRIPT_INPUT_FILE_1")
    fix="Set the secret environment variable LTA_DATAMALL_API_KEY in the Xcode Cloud workflow."
else
    key=$(security find-generic-password -s lta-datamall-api-key -w 2>&1) || problem="could not be read. security exited with $?. $key"
    fix="Run this in Terminal and paste the key: security add-generic-password -U -a datamall -s lta-datamall-api-key -w"
fi

if [ -z "$problem" ]; then
    case $key in
        '') problem="is empty." ;;
        *[!A-Za-z0-9+/=-]*) problem="contains characters that no key has." ;;
        *) if [ ${#key} -lt 16 ]; then problem="is too short."; fi ;;
    esac
fi
if [ -n "$problem" ]; then
    key=
    level=warning
    if [ "$ACTION" = install ]; then level=error; fi
    echo "$level: The LTA DataMall key $problem $fix"
fi

# printf is part of the shell, so the key never shows up in the arguments of a process.
printf %s "$key" > "$SCRIPT_OUTPUT_FILE_0"
[ "${level:-}" != error ]
