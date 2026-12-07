local M = {}

function M.check()
  vim.health.start('openlink')
  if vim.fn.has('nvim-0.10') == 1 then
    vim.health.ok('Neovim ' .. tostring(vim.version()))
  else
    vim.health.error('Neovim 0.10+ required (vim.system, vim.fn.getregion)')
  end
  local config = require('openlink').config
  for i, ref in ipairs(config.refs or {}) do
    local keys = table.concat(ref.keys or {}, ', ')
    if type(ref.keys) ~= 'table' or #ref.keys == 0 then
      vim.health.error(('refs[%d]: no keys'):format(i), { "keys = { 'ENG' }" })
    elseif type(ref.url) == 'function' then
      vim.health.ok(('refs[%d]: %s -> function'):format(i, keys))
    elseif type(ref.url) == 'string' and ref.url:find('%s', 1, true) then
      vim.health.ok(('refs[%d]: %s -> %s'):format(i, keys, ref.url))
    else
      vim.health.error(('refs[%d]: url must be a string with %%s or a function'):format(i))
    end
  end
  local browser = config.browser[1]
  if vim.fn.executable(browser) == 1 then
    vim.health.ok('browser: ' .. vim.fn.exepath(browser))
  else
    vim.health.error('browser not executable: ' .. browser, { "set it with setup({ browser = { 'brave' } })" })
  end
end

return M
