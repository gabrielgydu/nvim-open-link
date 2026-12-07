#!/usr/bin/env bash
# Ctrl+click end-to-end: real nvim TUI in a private tmux server, fed the SGR
# mouse sequences a terminal sends for Ctrl+left press/release.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
command -v tmux >/dev/null || { echo "SKIP  tmux not installed"; exit 0; }
DIR="$(mktemp -d)"
SOCK="openlink-test-$$"
trap 'tmux -L "$SOCK" kill-server 2>/dev/null; rm -rf "$DIR"' EXIT
LOG="$DIR/opened"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s"\n' "$LOG" > "$DIR/fake-browser"
chmod +x "$DIR/fake-browser"
cat > "$DIR/t.md" <<'MD'
- [ ] **Read the spec, once:** `docs/api/spec_v2.md` → http://wiki.local/#/p/Team/docs/api/spec_v2.md
plain text
x [docs](https://neovim.io/doc/) y
- Settings page (ENG-104): she adds a settings page
MD
cat > "$DIR/init.lua" <<LUA
vim.opt.rtp:prepend('$ROOT')
vim.o.mouse = 'a'
vim.o.wrap = false
require('openlink').setup({
  browser = { '$DIR/fake-browser' },
  notify = false,
  refs = { { keys = { 'ENG' }, url = 'https://linear.app/acme/issue/%s' } },
})
LUA

FAIL=0
check() { # name want
  local got=""
  for _ in $(seq 50); do [ -s "$LOG" ] && break; sleep 0.05; done
  [ -s "$LOG" ] && got="$(tail -n1 "$LOG")"
  rm -f "$LOG"
  if [ "$got" = "$2" ]; then echo "PASS  $1"; else echo "FAIL  $1  -- got '$got', want '$2'"; FAIL=1; fi
}
click() { # mode-keys col row (1-based screen cell)
  tmux -L "$SOCK" send-keys -t t -l $'\e[<16;'"$1;$2"'M'
  tmux -L "$SOCK" send-keys -t t -l $'\e[<16;'"$1;$2"'m'
}

tmux -L "$SOCK" -f /dev/null new-session -d -s t -x 140 -y 20 "nvim --clean -u '$DIR/init.lua' '$DIR/t.md'"
for _ in $(seq 100); do tmux -L "$SOCK" capture-pane -p -t t | grep -q 'plain text' && break; sleep 0.05; done

click 5 3
check 'ctrl+click on markdown link text opens target' 'https://neovim.io/doc/'
click 3 1
check 'ctrl+click at the start of the task line opens its url' 'http://wiki.local/#/p/Team/docs/api/spec_v2.md'
click 3 2
check 'ctrl+click on a line without a link opens nothing' ''
click 20 4
check 'ctrl+click on a reference opens the issue' 'https://linear.app/acme/issue/ENG-104'
click 40 4
check 'ctrl+click after a reference on its line opens the issue' 'https://linear.app/acme/issue/ENG-104'

# a quick second Ctrl+click is a double-click (<C-2-LeftMouse>): it must not
# fall through to the built-in tag jump (E433/E426), and opens the link once
click 3 1
click 3 1
sleep 0.5
n="$(cat "$LOG" 2>/dev/null | wc -l)"
rm -f "$LOG"
if [ "$n" -eq 1 ]; then echo "PASS  double ctrl+click opens once"; else echo "FAIL  double ctrl+click opens once  -- opened $n times"; FAIL=1; fi
if tmux -L "$SOCK" capture-pane -p -t t | grep -qE 'E433|E426'; then
  echo "FAIL  double ctrl+click: no tag error"; FAIL=1
else
  echo "PASS  double ctrl+click: no tag error"
fi

tmux -L "$SOCK" send-keys -t t i
sleep 0.2
click 6 3
check 'ctrl+click in insert mode opens the link' 'https://neovim.io/doc/'
tmux -L "$SOCK" send-keys -t t Escape

# a plain click must only move the cursor
tmux -L "$SOCK" send-keys -t t -l $'\e[<0;5;3M'
tmux -L "$SOCK" send-keys -t t -l $'\e[<0;5;3m'
check 'plain click opens nothing' ''

[ $FAIL -eq 0 ] && echo "ALL PASS" || echo "SOME FAILED"
exit $FAIL
