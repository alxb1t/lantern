#!/bin/bash
# For one look: the tests as `make check` runs them, over and over, and where the program stands when one run hangs.
set -u
began=$SECONDS; n=0; which=$1
# 1 and 2: the tests in windows, 2 with busy loops beside them. 3: all the others of the window suite, many times.
case $which in
  1) some=(--filter LanternLookTests) ;;
  2) some=(--filter LanternLookTests); for i in 1 2 3; do yes > /dev/null & done ;;
  3) some=(--filter LanternLookTests --skip OnScreen) ;;
esac
while (( SECONDS - began < 960 )); do
  n=$((n+1)); start=$SECONDS; : > "events.$n"
  (set -o pipefail; swift test --skip-build "${some[@]}" --event-stream-output-path "$PWD/events.$n" --event-stream-version 0 | tee "said.$n" > /dev/null) 2>&1 &
  run=$!; size=0; quiet=$SECONDS
  # It hangs when nothing has begun or ended for so long.
  while kill -0 $run 2>/dev/null && (( SECONDS - quiet < 100 )); do
    sleep 1; now=$(stat -f %z "events.$n" 2>/dev/null || echo 0); [ "$now" = "$size" ] || { size=$now; quiet=$SECONDS; }
  done
  echo "RUN $n: $((SECONDS-start)) s: $(grep -a 'Test run with' "said.$n" | tr '\n' ' ')"
  grep -a '✘' "said.$n" | head -20
  if kill -0 $run 2>/dev/null; then
    echo "HANGS"
    ps -axo pid,ppid,stat,etime,time,command | grep -vE ' (/System|/usr/libexec|/usr/sbin|/Library)' | cut -c1-180 | tail -60
    python3 - "events.$n" <<'P'
import json,sys
began={};t0=None;last=[]
for line in open(sys.argv[1]):
    try: e=json.loads(line)
    except ValueError: print("cut line"); continue
    if e["kind"]!="event": continue
    p=e["payload"]; k=p["kind"]; t=p["instant"]["absolute"]; t0=t0 or t
    if k=="runStarted": began={}; print("run started",round(t-t0,2))
    if k=="testStarted": began[p["testID"]]=t
    if k=="testEnded": began.pop(p["testID"],None)
    last.append((round(t-t0,2),k,p.get("testID","")))
print("UNFINISHED",len(began))
for i,t in sorted(began.items(),key=lambda x:x[1]): print(" ",round(t-t0,2),i)
print("LAST EVENTS")
for l in last[-25:]: print(" ",*l)
P
    for pid in $(pgrep -f swiftpm-testing); do
      echo "STACKS $pid"; sudo sample "$pid" 2 -mayDie -file "stacks.$pid" > /dev/null 2>&1; head -c 200000 "stacks.$pid"
      echo "TASKS $pid"; sudo perl -e 'alarm 60; exec @ARGV' xcrun swift-inspect dump-concurrency "$pid" 2>&1 | head -c 100000
    done
    exit 1
  fi
done
