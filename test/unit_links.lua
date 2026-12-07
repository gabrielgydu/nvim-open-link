-- Link detection unit test:
--   nvim --headless --clean --cmd "set rtp+=<repo>" -l test/unit_links.lua
local out = assert(io.open(os.getenv('TEST_RESULTS') or '/dev/stdout', 'w'))
local failures = 0
local function eq(name, got, want)
  local ok = got == want
  out:write((ok and 'PASS  ' or 'FAIL  ') .. name .. (ok and '' or ('  -- got ' .. vim.inspect(got) .. ', want ' .. vim.inspect(want))) .. '\n')
  if not ok then failures = failures + 1 end
end

local ol = require('openlink')
local at = ol.url_at

local task = '- [ ] **Read the spec, once:** `docs/api/spec_v2.md` → http://wiki.local/#/p/Team/docs/api/spec_v2.md'
local want = 'http://wiki.local/#/p/Team/docs/api/spec_v2.md'
eq('task line, cursor at col 0', at(task, 0), want)
eq('task line, cursor on the path', at(task, 35), want)
eq('task line, cursor on the url', at(task, #task - 5), want)
eq('task line, cursor on last byte', at(task, #task - 1), want)

eq('no link', at('just some text', 3), nil)
eq('empty line', at('', 0), nil)

local md = 'see [the docs](https://neovim.io/doc/) here'
eq('markdown link, cursor on text', at(md, 6), 'https://neovim.io/doc/')
eq('markdown link, cursor on target', at(md, 20), 'https://neovim.io/doc/')
eq('markdown link with title', at('[a](https://x.org/p "Title")', 1), 'https://x.org/p')
eq('markdown file link is not a url', at('[note](notes/a.md)', 1), nil)
eq('markdown link, angle target', at('[a](<https://x.org/a b>)', 1), 'https://x.org/a')

eq('autolink', at('mail <https://x.org/a> now', 8), 'https://x.org/a')
eq('trailing period', at('go to https://x.org/a.', 8), 'https://x.org/a')
eq('trailing comma', at('https://x.org/a, then', 0), 'https://x.org/a')
eq('in parentheses', at('(see https://x.org/a)', 6), 'https://x.org/a')
eq('balanced parens kept', at('https://en.wikipedia.org/wiki/Foo_(bar)', 0), 'https://en.wikipedia.org/wiki/Foo_(bar)')
eq('bold url', at('**https://x.org/a**', 3), 'https://x.org/a')
eq('backticked url', at('`https://x.org/a`', 3), 'https://x.org/a')
eq('www gets https', at('go www.example.com/x now', 0), 'https://www.example.com/x')
eq('www inside scheme url not doubled', at('https://www.example.com', 0), 'https://www.example.com')
eq('query and fragment', at('https://x.org/a?b=1&c=2#d', 0), 'https://x.org/a?b=1&c=2#d')
eq('multibyte before url', at('ação → https://x.org/ç', 0), 'https://x.org/ç')

local two = 'A https://a.org and B https://b.org'
eq('two links, cursor on first', at(two, 4), 'https://a.org')
eq('two links, cursor on second', at(two, 25), 'https://b.org')
eq('two links, cursor between: next one', at(two, 18), 'https://b.org')
eq('two links, cursor before both: first', at(two, 0), 'https://a.org')
eq('cursor after the last link: last one', at('https://a.org and text', 20), 'https://a.org')

eq('no refs configured: KEY-1 is plain text', at('ENG-1', 0), nil)

ol.setup({
  refs = {
    { keys = { 'ENG', 'OPS' }, url = 'https://linear.app/acme/issue/%s' },
    { keys = { 'JIRA' }, url = function(id) return 'https://jira.example/browse/' .. id:lower() end },
    { keys = { 'P-ENG' }, url = 'https://linear.app/acme/search?q=%s' },
  },
})
local issue = function(id) return 'https://linear.app/acme/issue/' .. id end

eq('ref alone', at('ENG-100', 0), issue('ENG-100'))
local note = '- Login form (ENG-101): she adds a password field, "on /login only".'
eq('ref in a note line, cursor at col 0', at(note, 0), issue('ENG-101'))
eq('ref in a note line, cursor after it', at(note, 40), issue('ENG-101'))
eq('ref in parens with a name after it', at('Shared route (ENG-102, Sam\'s): a route', 22), issue('ENG-102'))
eq('second key of a ref', at('see OPS-12.', 0), issue('OPS-12'))
eq('bold ref', at('**ENG-7**', 3), issue('ENG-7'))
eq('backticked ref', at('`ENG-7`', 1), issue('ENG-7'))
eq('ref in a branch name', at('git switch feature/ENG-12-fix-pay', 0), issue('ENG-12'))
eq('url form of a ref', at('JIRA-9', 0), 'https://jira.example/browse/jira-9')
eq('prefixed key is not a ref', at('FOO-ENG-12', 0), nil)
eq('ref followed by a letter is not a ref', at('ENG-12a', 0), nil)
eq('key without a number is not a ref', at('ENG- and ENG', 0), nil)
eq('lowercase key is not a ref', at('eng-12', 0), nil)
eq('key glued to a word is not a ref', at('XENG-12', 0), nil)
eq('unconfigured key is not a ref', at('UTF-8 and SHA-256', 0), nil)
eq('ref inside a url opens the url', at('https://linear.app/acme/issue/ENG-1/slug', 30), 'https://linear.app/acme/issue/ENG-1/slug')
eq('ref as markdown link text opens the target', at('[ENG-1](https://x.org/a)', 1), 'https://x.org/a')
local refs2 = 'ENG-1 then ENG-2'
eq('two refs, cursor on second', at(refs2, 12), issue('ENG-2'))
eq('two refs, cursor between: next one', at(refs2, 7), issue('ENG-2'))
eq('key with a hyphen (Linear project)', at('(P-ENG-44, "Shared Test Environment")', 0), 'https://linear.app/acme/search?q=P-ENG-44')
eq('project id is not also its issue', #ol.links('P-ENG-44'), 1)
eq('another prefix is not a project', at('XP-ENG-44 Q-ENG-44', 0), nil)
eq('ref and url, cursor on the ref', at('ENG-3 https://x.org/a', 1), issue('ENG-3'))

out:write(failures == 0 and 'ALL PASS\n' or (failures .. ' FAILED\n'))
out:close()
os.exit(failures == 0 and 0 or 1)
