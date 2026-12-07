-- Keymap end-to-end test with a fake browser that records its argv:
--   nvim --headless --clean --cmd "set rtp+=<repo>" -l test/e2e_keys.lua
local out = assert(io.open(os.getenv('TEST_RESULTS') or '/dev/stdout', 'w'))
local failures = 0
local function eq(name, got, want)
  local ok = got == want
  out:write((ok and 'PASS  ' or 'FAIL  ') .. name .. (ok and '' or ('  -- got ' .. vim.inspect(got) .. ', want ' .. vim.inspect(want))) .. '\n')
  if not ok then failures = failures + 1 end
end

local dir = vim.fn.tempname()
vim.fn.mkdir(dir, 'p')
local log = dir .. '/opened'
local fake = dir .. '/fake-browser'
vim.fn.writefile({ '#!/bin/sh', 'printf "%s\\n" "$*" >> "' .. log .. '"' }, fake)
vim.fn.setfperm(fake, 'rwx------')

require('openlink').setup({
  browser = { fake },
  notify = false,
  refs = { { keys = { 'ENG' }, url = 'https://linear.app/acme/issue/%s' } },
})

local function opened()
  vim.wait(2000, function() return vim.fn.filereadable(log) == 1 end, 10)
  local lines = vim.fn.filereadable(log) == 1 and vim.fn.readfile(log) or {}
  vim.fn.delete(log)
  return lines[#lines]
end

local task = '- [ ] **Read the spec, once:** `docs/api/spec_v2.md` → http://wiki.local/#/p/Team/docs/api/spec_v2.md'
local want = 'http://wiki.local/#/p/Team/docs/api/spec_v2.md'
vim.o.mouse = 'a'
vim.o.wrap = false
vim.api.nvim_buf_set_lines(0, 0, -1, false, {
  task,
  'plain text',
  'x [docs](https://neovim.io/doc/) y',
  '- Save button (ENG-103): she gives the Save button a second path',
})

vim.api.nvim_win_set_cursor(0, { 1, 0 })
vim.api.nvim_feedkeys('gx', 'x', false)
eq('gx at col 0 opens the line url', opened(), want)

vim.api.nvim_win_set_cursor(0, { 3, 3 })
vim.api.nvim_feedkeys('gx', 'x', false)
eq('gx on markdown link text opens target', opened(), 'https://neovim.io/doc/')

vim.api.nvim_win_set_cursor(0, { 3, 0 })
vim.api.nvim_feedkeys('vg_gx', 'x', false)
eq('visual gx opens link in selection', opened(), 'https://neovim.io/doc/')
eq('visual gx leaves visual mode', vim.fn.mode(), 'n')

vim.api.nvim_win_set_cursor(0, { 2, 0 })
vim.api.nvim_feedkeys('gx', 'x', false)
eq('gx on a line without a link opens nothing', opened(), nil)

vim.api.nvim_win_set_cursor(0, { 4, 0 })
vim.api.nvim_feedkeys('gx', 'x', false)
eq('gx on a line with a reference opens the issue', opened(), 'https://linear.app/acme/issue/ENG-103')

vim.cmd('OpenLink https://example.org/cmd')
eq(':OpenLink <url>', opened(), 'https://example.org/cmd')

vim.cmd('OpenLink ENG-42')
eq(':OpenLink <reference>', opened(), 'https://linear.app/acme/issue/ENG-42')

vim.cmd('OpenLink not-a-ref')
eq(':OpenLink <other text> opens it as given', opened(), 'not-a-ref')

vim.fn.delete(dir, 'rf')
out:write(failures == 0 and 'ALL PASS\n' or (failures .. ' FAILED\n'))
out:close()
os.exit(failures == 0 and 0 or 1)
