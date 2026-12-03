local M = {}

function M.check()
  vim.health.start('openlink')
  if vim.fn.has('nvim-0.10') == 1 then
    vim.health.ok('Neovim ' .. tostring(vim.version()))
  else
    vim.health.error('Neovim 0.10+ required (vim.system, vim.fn.getregion)')
  end
  local browser = require('openlink').config.browser[1]
  if vim.fn.executable(browser) == 1 then
    vim.health.ok('browser: ' .. vim.fn.exepath(browser))
  else
    vim.health.error('browser not executable: ' .. browser, { "set it with setup({ browser = { 'brave' } })" })
  end
end

return M
