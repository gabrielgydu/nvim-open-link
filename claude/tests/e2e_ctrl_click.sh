#!/usr/bin/env bash
# Ctrl+click end-to-end in a real Claude Code TUI (fullscreen), with the mod
# loaded by --plugin-dir and a fake browser. Asks the model for one short
# reply, so it needs a signed-in `claude` and spends a few tokens. Claude Code
# loads no hooks module in an untrusted workspace, so it runs in E2E_CWD
# (default $HOME), which must be a folder you have trusted:
#   claude/tests/e2e_ctrl_click.sh
set -u
MOD="$(cd "$(dirname "$0")/.." && pwd)"
command -v tmux >/dev/null || { echo "SKIP  tmux not installed"; exit 0; }
command -v claude >/dev/null || { echo "SKIP  claude not installed"; exit 0; }
unset TMUX
DIR="$(mktemp -d)"
SOCK="issue-links-e2e-$$"
trap 'tmux -L "$SOCK" kill-server 2>/dev/null; rm -rf "$DIR"' EXIT
LOG="$DIR/opened"
mkdir -p "$DIR/bin"
for b in fake-browser bin/xdg-open bin/brave bin/firefox bin/sensible-browser; do
  printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s"\n' "$LOG" > "$DIR/$b"
  chmod +x "$DIR/$b"
done
cat > "$DIR/settings.json" <<'JSON'
{
  "tui": "fullscreen",
  "pluginConfigs": {
    "issue-links": { "options": { "keys": "ENG, OPS", "url": "https://linear.app/acme/issue/%s", "projectUrl": "https://linear.app/acme/search?q=%s" } }
  }
}
JSON

tmux -L "$SOCK" -f /dev/null new-session -d -s t -x 160 -y 40 -c "${E2E_CWD:-$HOME}" \
  "env BROWSER='$DIR/fake-browser' PATH='$DIR/bin:$PATH' claude --plugin-dir '$MOD' --settings '$DIR/settings.json' --model haiku 'Reply with exactly this line and nothing else, no code formatting: Save button (ENG-103) and OPS-3 are done, see P-ENG-44.'"

row="" col="" pcol=""
for _ in $(seq 120); do
  screen="$(tmux -L "$SOCK" capture-pane -p -t t)"
  # the reply's line, not the prompt's: the prompt also holds ENG-103
  hit="$(printf '%s\n' "$screen" | python3 -c '
import sys, unicodedata
w = lambda s: sum(2 if unicodedata.east_asian_width(c) in "WF" else 1 for c in s)
for n, line in enumerate(sys.stdin.read().split("\n"), 1):
    if "ENG-103" in line and "P-ENG-44" in line and "Reply with" not in line:
        print(n, w(line[:line.index("ENG-103")]) + 3, w(line[:line.index("P-ENG-44")]) + 3)
')"
  [ -n "$hit" ] && { read -r row col pcol <<<"$(printf '%s\n' "$hit" | tail -n1)"; break; }
  sleep 0.5
done
if [ -z "$row" ]; then
  echo "FAIL  the reply never showed ENG-103"; tmux -L "$SOCK" capture-pane -p -t t | tail -20; exit 1
fi
echo "INFO  reply line at row $row, clicking col $col"
sleep 1

FAIL=0
if tmux -L "$SOCK" capture-pane -e -p -t t | grep -q $'\e]8;[^;]*;https://linear.app/acme/issue/ENG-103\e'; then
  echo "PASS  the reference is drawn as a link"
else
  echo "FAIL  the reference is drawn as a link  -- no OSC 8 link (is ${E2E_CWD:-$HOME} a trusted workspace?)"; FAIL=1
fi
check() { # name want
  local got=""
  for _ in $(seq 60); do [ -s "$LOG" ] && break; sleep 0.05; done
  [ -s "$LOG" ] && got="$(tail -n1 "$LOG")"
  rm -f "$LOG"
  if [ "$got" = "$2" ]; then echo "PASS  $1"; else echo "FAIL  $1  -- got '$got', want '$2'"; FAIL=1; fi
}
click() { # button col row
  tmux -L "$SOCK" send-keys -t t -l $'\e[<'"$1;$2;$3"'M'
  tmux -L "$SOCK" send-keys -t t -l $'\e[<'"$1;$2;$3"'m'
}

click 16 "$col" "$row"
check 'ctrl+click on a reference in a reply opens the issue' 'https://linear.app/acme/issue/ENG-103'
click 16 "$pcol" "$row"
check 'ctrl+click on a project ID opens the project search' 'https://linear.app/acme/search?q=P-ENG-44'
click 0 "$col" "$row"
sleep 1
check 'a plain click opens nothing' ''

[ $FAIL -eq 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $FAIL
