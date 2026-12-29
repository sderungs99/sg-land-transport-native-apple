#!/bin/sh
# Xcode Cloud runs this before xcodebuild. It hands the secret variable to the build phase in bundle-key.sh.
# Only an archive gets the key, so the products of build and test actions never contain it.
set -eu
[ "$CI_XCODEBUILD_ACTION" = archive ] || exit 0
umask 077
printf %s "${LTA_DATAMALL_API_KEY:-}" > "$(dirname "$0")/datamall-key"
