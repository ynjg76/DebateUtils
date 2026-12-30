#!/bin/bash
# Runs the tests. Command line tools alone do not put Swift Testing on the
# search path, so add it when Xcode is not selected.
set -euo pipefail
cd "$(dirname "$0")/.."
dir="$(xcode-select -p)"
flags=()
if [[ "$dir" == *CommandLineTools* ]]; then
  fw="$dir/Library/Developer/Frameworks"; lib="$dir/Library/Developer/usr/lib"
  flags=(-Xswiftc -F -Xswiftc "$fw" -Xlinker -F -Xlinker "$fw"
         -Xlinker -rpath -Xlinker "$fw" -Xlinker -rpath -Xlinker "$lib")
fi
exec swift test ${flags[@]+"${flags[@]}"} "$@"
