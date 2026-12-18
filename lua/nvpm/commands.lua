-- :Nvpm <action>
local state = require("nvpm.state")
local util = require("nvpm.util")

local M = {}

local function actions()
  local nvpm = require("nvpm")
  return {
    update = function() nvpm.update() end,
    clean = function() nvpm.clean() end,
    restore = function() nvpm.restore() end,
    list = function() nvpm.list() end,
    log = function() nvpm.log() end,
    load = function(args) nvpm.load(args[2], ":Nvpm load") end,
  }
end

local function starts(lead, items)
  return vim.tbl_filter(function(s) return vim.startswith(s, lead) end, items)
end

function M.register()
  vim.api.nvim_create_user_command("Nvpm", function(o)
    local action = o.fargs[1] or "list"
    local fn = actions()[action]
    if not fn then
      return util.notify("usage: :Nvpm [update|clean|restore|list|log|load <name>]", vim.log.levels.WARN)
    end
    fn(o.fargs)
  end, {
    nargs = "*",
    complete = function(lead, line)
      local parts = vim.split(vim.trim(line), "%s+")
      if #parts <= 2 and not (line:match("%s$") and #parts == 2) then
        return starts(lead, { "clean", "list", "load", "log", "restore", "update" })
      end
      if parts[2] == "load" then return starts(lead, vim.tbl_keys(state.plugins)) end
      return {}
    end,
  })
end

return M
