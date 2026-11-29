#!/bin/bash
# safari-run.sh RUN_ID "query": open the probe in real Safari, wait for done/fail (max 5 min), print the outcome,
# close the tab. Safari can't be driven by Playwright; the page reports to the probe server's /log instead.
RUN="$1"; QUERY="$2"; LOG="${LOG:-/tmp/probe.log}"
open -a Safari "http://localhost:${PORT:-8090}/?run=$RUN&$QUERY"
for _ in $(seq 1 75); do sleep 4; grep -q "\"run\":\"$RUN\".*\"kind\":\"\(done\|fail\)\"" "$LOG" && break; done
grep "\"run\":\"$RUN\"" "$LOG" | grep '"kind":"\(resources\|loaded\|result\|fail\|error\|window.error\|unhandledrejection\)"' | cut -c1-420
osascript -e 'tell application "Safari"' -e 'repeat with w in windows' -e 'close (every tab of w whose URL contains "localhost:8090")' -e 'end repeat' -e 'end tell' > /dev/null 2>&1
sleep 3
