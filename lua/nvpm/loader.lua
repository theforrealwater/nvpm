-- Loading is :packadd plus a log line. No hooks, no merging, no inference.
local state = require("nvpm.state")
local trace = require("nvpm.trace")
local util = require("nvpm.util")

local M = {}

-- Idempotent: the first call sources the plugin; every later call returns
-- immediately without touching :packadd or the log.
--
-- This is plain :packadd, not :packadd!, on purpose (verified on Neovim 0.11):
--   :packadd   adds to 'runtimepath' AND sources plugin/ files right away,
--              even while init.lua is still running, so the plugin is ready
--              on the next line.
--   :packadd!  only adds to 'runtimepath'; plugin/ files are sourced after
--              startup, and never if the call happens later.
--   A second :packadd of the same plugin sources its plugin/ files AGAIN,
--   which is why the loaded flag below matters.
function M.load(name, kind, where)
  local p = state.plugins[name]
  if not p then
    util.notify(("load: unknown plugin '%s' (add() it first)"):format(name), vim.log.levels.ERROR)
    return false
  end
  if p.loaded then return not p.failed end
  if not state.installed(p) then
    util.notify(("load: '%s' is not installed"):format(name), vim.log.levels.ERROR)
    return false
  end

  -- set before sourcing, so a plugin that calls load() on itself cannot recurse
  p.loaded = true

  local t = trace.now()
  local ok, err = pcall(vim.cmd.packadd, p.name)
  if not ok then
    p.failed = true -- reported once; later calls just return false
    util.notify(("load: '%s' failed: %s"):format(name, err), vim.log.levels.ERROR)
    return false
  end

  trace.record({ at = t, kind = kind, name = name, took = trace.now() - t, where = where })
  return true
end

return M
