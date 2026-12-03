# nvim-open-link

Open the link under the cursor in your browser (Brave by default), with `gx` or Ctrl+click.

The cursor does not have to be on the link: if it is not, the nearest link on the line opens (the first one after the cursor, else the last one before it).

So on a task line like this, `gx` anywhere on the line opens the URL at its end:

```markdown
- [ ] **Read the spec, once:** `docs/api/spec_v2.md` → http://wiki.local/#/p/Team/docs/api/spec_v2.md
```

## What counts as a link

- Bare URLs with a scheme (`https://…`, `http://wiki.local/…`, `file://…`), with sentence punctuation and unbalanced closing brackets trimmed off the end.
- `www.…` without a scheme, opened as `https://www.…`.
- Markdown links `[text](target)`: the cursor on the text opens the target.

  Targets without a scheme (`[note](a.md)`) are file links and are skipped.
- Autolinks `<https://…>`.

## Keys

| Key | Mode | Opens |
|---|---|---|
| `gx` | normal | the link under the cursor, else the nearest one on the line |
| `gx` | visual | the first link in the selection |
| `Ctrl+click` | normal, insert | the link at the click, else the nearest one on that line |

`:OpenLink` opens the link under the cursor; `:OpenLink <url>` opens that URL.

A plain click still only moves the cursor.

`gx` replaces Neovim's built-in `gx` (which needs the cursor on the URL and goes through `xdg-open`), and Ctrl+click replaces the built-in Ctrl+click tag jump.

## Install

Requires Neovim 0.10+ (developed on 0.12).

lazy.nvim:

```lua
{
  'gabrielgydu/nvim-open-link',
  main = 'openlink',
  opts = {},
}
```

vim-plug:

```vim
Plug 'gabrielgydu/nvim-open-link'
" after plug#end():
lua require('openlink').setup()
```

## Options

Defaults:

```lua
require('openlink').setup({
  browser = { 'brave' },       -- argv; the URL is appended
  keymaps = {
    open = 'gx',               -- false to disable
    mouse = '<C-LeftMouse>',   -- false to disable
  },
  notify = true,               -- echo the URL being opened
})
```

The browser runs detached, so closing Neovim does not close it.

`:checkhealth openlink` checks that the browser command exists.

## Terminal

Ctrl+click needs `set mouse=a` and a terminal that passes Ctrl+click through to the application.

st does unless `mshortcuts` binds Ctrl+Button1; Shift+click stays st's own selection (`forcemousemod`).

## Tests

```sh
test/run_all.sh
```

`unit_links` covers link detection, `e2e_keys` drives the keymaps headless against a fake browser, and `e2e_mouse` runs Neovim in a private tmux server and sends it the SGR mouse sequences a terminal sends for Ctrl+click.
