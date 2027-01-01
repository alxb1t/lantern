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
  n=$((n+1)); start=$SECONDS
  # A terminal of its own: into a pipe the tests write only 16 KB at a time.
  script -q /dev/null swift test --skip-build "${some[@]}" > "said.$n" 2>&1 < /dev/null &
  run=$!; size=0; quiet=$SECONDS
  # It hangs when nothing has begun or ended for so long.
  while kill -0 $run 2>/dev/null && (( SECONDS - quiet < 90 )); do
    sleep 1; now=$(stat -f %z "said.$n"); [ "$now" = "$size" ] || { size=$now; quiet=$SECONDS; }
  done
  echo "RUN $n: $((SECONDS-start)) s: $(grep -a 'Test run with' "said.$n" | tr -d '\r' | tr '\n' ' ')"
  grep -a '✘' "said.$n" | head -20
  if kill -0 $run 2>/dev/null; then
    echo "HANGS"
    ps -axo pid,ppid,stat,etime,time,command | grep -vE ' (/System|/usr/libexec|/usr/sbin|/Library)' | cut -c1-180 | tail -60
    python3 - "said.$n" <<'P'
import re,sys
began=[];lines=[]
for line in open(sys.argv[1],errors="replace"):
    line=re.sub(r"\x1b\[[0-9;]*m|\r","",line).strip()
    lines.append(line)
    if "Test run started" in line: began=[]
    m=re.match(r"\S+ +Test (?:case passing .*? to )?\"?([A-Za-z0-9]+)\(",line)
    if not m: continue
    if line.endswith("started."): began.append(m[1])
    elif " after " in line and m[1] in began: began.remove(m[1])
print("UNFINISHED",len(began),*began)
print("LAST LINES"); print(*lines[-25:],sep="\n")
P
    for pid in $(pgrep -f swiftpm-testing); do
      echo "STACKS $pid"; sudo sample "$pid" 2 -mayDie -file "stacks.$pid" > /dev/null 2>&1; head -c 200000 "stacks.$pid"
      echo "TASKS $pid"; sudo perl -e 'alarm 60; exec @ARGV' xcrun swift-inspect dump-concurrency "$pid" 2>&1 | head -c 100000
    done
    exit 1
  fi
done
