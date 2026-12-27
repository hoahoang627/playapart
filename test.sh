#!/bin/sh
# Runs the unit tests. They need no AirPlay device and change nothing on the Mac.
set -eu
cd "$(dirname "$0")"
swift test
