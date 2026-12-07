-- openlink: open the link under (or nearest to) the cursor in a browser.
local M = {}

local defaults = {
  -- argv of the browser; the URL is appended as the last argument
  browser = { 'brave' },
  keymaps = {
    -- normal mode: link under the cursor, else the nearest one on the line;
    -- visual mode: the first link in the selection. false disables it.
    open = 'gx',
    -- normal and insert mode: link at the click, else the nearest on that line
    mouse = '<C-LeftMouse>',
  },
  -- echo the URL being opened
  notify = true,
  -- issue references such as ENG-123, each opened as its url with %s replaced
  -- by the reference (url may also be a function of it):
  --   { { keys = { 'ENG', 'OPS' }, url = 'https://linear.app/acme/issue/%s' } }
  refs = {},
}

M.config = vim.deepcopy(defaults)

-- characters a bare URL can contain
local URL_CHAR = '[^%s<>"\'`]'
local SCHEME = '%a[%w+.-]*://'

local function is_link_target(s)
  return s:match('^%a[%w+.-]*:') ~= nil or s:match('^www%.') ~= nil
end

local function count(s, ch)
  return select(2, s:gsub('%' .. ch, ''))
end

-- Drop sentence punctuation and unbalanced closing brackets from the end of a
-- bare URL, so "see https://x.org/a." and "(https://x.org/a)" give the URL.
local function trim(url)
  while #url > 0 do
    local last = url:sub(-1)
    if last:match('[.,;:!?*_~]') then
      url = url:sub(1, -2)
    elseif last == ')' and count(url, ')') > count(url, '(') then
      url = url:sub(1, -2)
    elseif last == ']' and count(url, ']') > count(url, '[') then
      url = url:sub(1, -2)
    else
      break
    end
  end
  return url
end

-- The URL a reference opens: ref.url with %s replaced by the reference, or
-- ref.url(id) when it is a function.
local function ref_url(ref, id)
  if type(ref.url) == 'function' then
    return ref.url(id)
  end
  return (ref.url:gsub('%%s', function()
    return id
  end))
end

local function overlaps(spans, s, e)
  for _, sp in ipairs(spans) do
    if s <= sp.e and e >= sp.s then
      return true
    end
  end
  return false
end

-- All links on a line, as { s, e, url } with 1-based inclusive byte spans.
-- A markdown link spans its whole "[text](target)", so the cursor on the text
-- opens the target.
function M.links(line)
  local spans = {}

  local init = 1
  while true do
    local s, e, target = line:find('%[[^%]]*%]%(%s*<?([^%s)>]+)>?[^)]*%)', init)
    if not s then
      break
    end
    if is_link_target(target) then
      spans[#spans + 1] = { s = s, e = e, url = target }
    end
    init = e + 1
  end

  init = 1
  while true do
    local s, e, target = line:find('<(' .. SCHEME .. '[^%s>]+)>', init)
    if not s then
      break
    end
    if not overlaps(spans, s, e) then
      spans[#spans + 1] = { s = s, e = e, url = target }
    end
    init = e + 1
  end

  for _, pat in ipairs({ '%f[%w]' .. SCHEME .. URL_CHAR .. '+', '%f[%w]www%.' .. URL_CHAR .. '+' }) do
    init = 1
    while true do
      local s, e = line:find(pat, init)
      if not s then
        break
      end
      local url = trim(line:sub(s, e))
      local ue = s + #url - 1
      if #url > 0 and not overlaps(spans, s, ue) then
        spans[#spans + 1] = { s = s, e = ue, url = url }
      end
      init = e + 1
    end
  end

  -- issue references: KEY-123 as a whole word, so FOO-KEY-1 and KEY-1a are
  -- not one; inside a URL or a markdown link the link wins
  for _, ref in ipairs(M.config.refs or {}) do
    for _, key in ipairs(ref.keys or {}) do
      init = 1
      local pat = '%f[%w_%-]' .. vim.pesc(key) .. '%-%d+%f[^%w_]'
      while true do
        local s, e = line:find(pat, init)
        if not s then
          break
        end
        if not overlaps(spans, s, e) then
          spans[#spans + 1] = { s = s, e = e, url = ref_url(ref, line:sub(s, e)) }
        end
        init = e + 1
      end
    end
  end

  table.sort(spans, function(a, b)
    return a.s < b.s
  end)
  for _, sp in ipairs(spans) do
    if sp.url:match('^www%.') then
      sp.url = 'https://' .. sp.url
    end
  end
  return spans
end

-- The link at byte column col (0-based, as nvim_win_get_cursor gives it); if
-- none is under it, the first link after it, else the last one before it.
function M.url_at(line, col)
  local spans = M.links(line)
  local c = col + 1
  for _, sp in ipairs(spans) do
    if sp.s <= c and c <= sp.e then
      return sp.url
    end
  end
  for _, sp in ipairs(spans) do
    if sp.s > c then
      return sp.url
    end
  end
  return spans[#spans] and spans[#spans].url or nil
end

function M.open(url)
  local cmd = vim.list_extend(vim.deepcopy(M.config.browser), { url })
  if vim.fn.executable(cmd[1]) ~= 1 then
    vim.notify('openlink: browser not executable: ' .. cmd[1], vim.log.levels.ERROR)
    return false
  end
  local ok, err = pcall(vim.system, cmd, { detach = true, stdout = false, stderr = false })
  if not ok then
    vim.notify('openlink: ' .. tostring(err), vim.log.levels.ERROR)
    return false
  end
  if M.config.notify then
    vim.api.nvim_echo({ { 'openlink: ' .. url } }, false, {})
  end
  return true
end

function M.open_under_cursor()
  local col = vim.api.nvim_win_get_cursor(0)[2]
  local url = M.url_at(vim.api.nvim_get_current_line(), col)
  if not url then
    vim.notify('openlink: no link on this line', vim.log.levels.WARN)
    return false
  end
  return M.open(url)
end

function M.open_selection()
  local text = table.concat(
    vim.fn.getregion(vim.fn.getpos('v'), vim.fn.getpos('.'), { type = vim.fn.mode() }),
    ' '
  )
  vim.api.nvim_feedkeys(vim.keycode('<Esc>'), 'nx', false)
  local first = M.links(text)[1]
  if not first then
    vim.notify('openlink: no link in the selection', vim.log.levels.WARN)
    return false
  end
  return M.open(first.url)
end

function M.setup(opts)
  M.config = vim.tbl_deep_extend('force', vim.deepcopy(defaults), opts or {})
  local km = M.config.keymaps

  if km.open then
    vim.keymap.set('n', km.open, M.open_under_cursor, { desc = 'Open link in browser' })
    vim.keymap.set('x', km.open, M.open_selection, { desc = 'Open link in selection in browser' })
  end
  if km.mouse then
    vim.keymap.set(
      { 'n', 'i' },
      km.mouse,
      '<LeftMouse><Cmd>lua require("openlink").open_under_cursor()<CR>',
      { desc = 'Open clicked link in browser' }
    )
  end

  vim.api.nvim_create_user_command('OpenLink', function(a)
    if a.args ~= '' then
      -- an argument that is exactly a reference (or a link) opens its URL
      local l = M.links(a.args)[1]
      M.open((l and l.s == 1 and l.e == #a.args) and l.url or a.args)
    else
      M.open_under_cursor()
    end
  end, { nargs = '?', desc = 'Open the given URL or reference, or the link under the cursor, in the browser' })
end

return M
