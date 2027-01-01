#!/bin/bash
# For one look: the tests of LanternKit over and over, and what hangs when one run does.
set -u
began=$SECONDS; n=0
while (( SECONDS - began < 780 )); do
  n=$((n+1)); start=$SECONDS
  script -q /dev/null swift test --skip-build --filter LanternKitTests > "said.$n" 2>&1 < /dev/null &
  run=$!
  while kill -0 $run 2>/dev/null && (( SECONDS - start < 180 )); do sleep 1; done
  echo "RUN $n: $((SECONDS-start)) s: $(grep -a 'Test run with' "said.$n" | tr -d '\r')"
  grep -a '✘' "said.$n" | head -20
  if kill -0 $run 2>/dev/null; then
    echo "HANGS"
    ps -axo pid,ppid,stat,etime,command | grep -E 'swiftpm-testing|launchctl|system_profiler|/bin/ps|LanternKit' | grep -v grep | cut -c1-200
    for pid in $(pgrep -f swiftpm-testing); do sample "$pid" 3 -mayDie -file "stacks.$pid" > /dev/null 2>&1; head -c 150000 "stacks.$pid"; done
    echo "WHAT WAS SAID"; cat "said.$n"
    exit 1
  fi
done
