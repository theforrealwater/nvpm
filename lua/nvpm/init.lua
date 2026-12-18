-- nvpm public API:
--   add(src, opts)   install if missing, then load (unless lazy = true)
--   load(name)       load a lazy plugin, from your own keymap/autocmd/command
--   update() clean() restore() list() log()
local state = require("nvpm.state")
local spec = require("nvpm.spec")
local installer = require("nvpm.installer")
local loader = require("nvpm.loader")
local build = require("nvpm.build")
local trace = require("nvpm.trace")
local lock = require("nvpm.lock")
local git = require("nvpm.git")
local util = require("nvpm.util")

local M = {}

vim.opt.packpath:append(state.root)
require("nvpm.commands").register()

function M.add(src, opts)
  local where = trace.where()
  local p, is_new = spec.register(src, opts)
  if not is_new then return end

  local fresh = not state.installed(p)
  if fresh and not installer.install(p) then return end

  if p.lazy then
    trace.record({ at = trace.now(), kind = "lazy", name = p.name, took = 0, where = where })
  else
    loader.load(p.name, "add", where)
  end

  if fresh then
    local ok, err = build.finish_sync(p)
    if not ok then util.notify(p.name .. ": build failed: " .. err, vim.log.levels.ERROR) end
  end
end

-- Safe to call from a keymap or autocmd that fires many times: once the plugin
-- is loaded this is one table lookup (no stack walk, no :packadd, no log entry).
function M.load(name, where)
  local p = state.plugins[name]
  if p and p.loaded then return not p.failed end
  return loader.load(name, "load", where or trace.where())
end

function M.update() installer.update_all() end
function M.clean() installer.clean() end
function M.restore() lock.restore() end
function M.log() trace.show() end

function M.list()
  local lines = {}
  for _, name in ipairs(state.order) do
    local p = state.plugins[name]
    local status = not state.installed(p) and "missing"
      or p.failed and "failed to load"
      or p.loaded and "loaded"
      or "installed, not loaded"
    local head = state.installed(p) and (git.head(p) or ""):sub(1, 7) or ""
    table.insert(lines, string.format("%-28s %-22s %s", name, status, head))
  end
  util.notify("\n" .. table.concat(lines, "\n"))
end

return M
