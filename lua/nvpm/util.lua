local M = {}

function M.notify(msg, level)
  vim.notify("[nvpm] " .. msg, level or vim.log.levels.INFO)
end

return M
