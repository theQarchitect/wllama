#!/bin/bash
# footprint.sh SECONDS OUT: sample the memory footprint of every Safari WebContent and GPU process once a second and
# print, per process, the peak (iOS ends a page by its footprint, so this is the number to keep small).
SECS="${1:-90}"; OUT="${2:-/tmp/footprint.tsv}"; : > "$OUT"
for _ in $(seq 1 "$SECS"); do
  for pid in $(pgrep -f "com.apple.WebKit.WebContent|com.apple.WebKit.GPU"); do
    footprint "$pid" 2>/dev/null | head -2 | tail -1 | sed -E "s/^(com\.apple\.WebKit\.[A-Za-z]+) \[([0-9]+)\].*Footprint: ([0-9.]+) (KB|MB|GB).*/\1\t\2\t\3\t\4/" >> "$OUT"
  done
  sleep 1
done
awk -F'\t' '{v=$3; if($4=="KB")v/=1024; if($4=="GB")v*=1024; k=$1" "$2; if(v>m[k])m[k]=v} END{for(k in m) if(m[k]>200) printf "%s peak %.0f MB\n", k, m[k]}' "$OUT"
