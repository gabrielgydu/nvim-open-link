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
- Issue references such as `ENG-123`, for the keys you configure under `refs` (see [Issue references](#issue-references)).

## Keys

| Key | Mode | Opens |
|---|---|---|
| `gx` | normal | the link under the cursor, else the nearest one on the line |
| `gx` | visual | the first link in the selection |
| `Ctrl+click` | normal, insert | the link at the click, else the nearest one on that line |

`:OpenLink` opens the link under the cursor; `:OpenLink <url>` opens that URL, and `:OpenLink ENG-123` opens that issue.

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
  refs = {},                   -- issue references, see below
})
```

### Issue references

`refs` turns issue keys into links, for Linear, Jira or any tracker whose issue URL ends in the key:

```lua
require('openlink').setup({
  refs = {
    { keys = { 'ENG', 'OPS' }, url = 'https://linear.app/your-workspace/issue/%s' },
    { keys = { 'PROJ' }, url = function(id) return 'https://jira.example.com/browse/' .. id end },
  },
})
```

`%s` in `url` is replaced by the reference (`ENG-123`); a function gets the reference and returns the URL.

A reference is `KEY-<digits>` as a whole word: `ENG-12` in `(ENG-12, …)`, `**ENG-12**` or `feature/ENG-12-fix` counts; `FOO-ENG-12`, `ENG-12a` and `eng-12` do not.

Inside a URL or a markdown link, the link wins.

Keys may hold a hyphen.

Linear's project IDs (`P-ENG-12`) have no URL of their own, so open them in Linear's search, where the project is the only result:

```lua
{ keys = { 'P-ENG' }, url = 'https://linear.app/your-workspace/search?q=%s' },
```

The browser runs detached, so closing Neovim does not close it.

`:checkhealth openlink` checks that the browser command exists.

## Terminal

Ctrl+click needs `set mouse=a` and a terminal that passes Ctrl+click through to the application.

st does unless `mshortcuts` binds Ctrl+Button1; Shift+click stays st's own selection (`forcemousemod`).

## Claude Code

`claude/` is a Claude Code mod, `issue-links`, that draws the same issue references in Claude's replies as links.

In the fullscreen TUI (`"tui": "fullscreen"`), Ctrl+click on one opens it in `$BROWSER`; elsewhere the terminal opens the OSC 8 link as it opens any other.

Only the drawing changes: the stored reply, `/copy` and the model's context keep the text as written.

Code spans that hold just a reference become links too; fenced code, other code spans, markdown links and URLs are left alone.

Load it from this folder for every session in `~/.claude/settings.json`, with its options; `projectUrl` is optional and links Linear's project IDs (`P-ENG-12`) for the same keys:

```json
{
  "env": {
    "CLAUDE_CODE_PLUGIN_DIRS": "/path/to/nvim-open-link/claude"
  },
  "pluginConfigs": {
    "issue-links": {
      "options": {
        "keys": "ENG, OPS",
        "url": "https://linear.app/your-workspace/issue/%s",
        "projectUrl": "https://linear.app/your-workspace/search?q=%s"
      }
    }
  }
}
```

`/config` lists the options too.

Claude Code loads no hooks module in a workspace you have not trusted, so references stay plain text there.

## Tests

```sh
test/run_all.sh
```

`unit_links` covers link detection, `e2e_keys` drives the keymaps headless against a fake browser, and `e2e_mouse` runs Neovim in a private tmux server and sends it the SGR mouse sequences a terminal sends for Ctrl+click.

The Claude Code mod:

```sh
claude plugin test claude       # linkify and the render hook
claude/tests/e2e_ctrl_click.sh  # real TUI, Ctrl+click, fake browser; spends a few tokens
```

The end-to-end test runs Claude in a private tmux server in `E2E_CWD` (default `$HOME`), which must be a trusted workspace.
