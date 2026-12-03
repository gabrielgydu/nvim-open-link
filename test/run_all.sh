#!/usr/bin/env bash
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
FAIL=0
for t in unit_links e2e_keys; do
  echo "== $t =="
  out="$(mktemp)"
  TEST_RESULTS="$out" nvim --headless --clean --cmd "set rtp+=$ROOT" -l "$ROOT/test/$t.lua" >/dev/null 2>&1 || FAIL=1
  cat "$out"
  rm -f "$out"
done
echo "== e2e_mouse =="
"$ROOT/test/e2e_mouse.sh" || FAIL=1
[ $FAIL -eq 0 ] && echo "SUITE PASS" || echo "SUITE FAIL"
exit $FAIL
