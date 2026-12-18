-- Installing happens right inside add() (blocking), so the next line of your
-- config can require() the plugin. Updating only ever happens when you ask.
local state = require("nvpm.state")
local git = require("nvpm.git")
local build = require("nvpm.build")
local lock = require("nvpm.lock")
local trace = require("nvpm.trace")
local util = require("nvpm.util")

local M = {}

local function pinned(p)
  return p.commit or p.tag
end

-- Clone only. add() loads the plugin and then runs build.finish_sync, so a
-- :Command build always sees a loaded plugin.
function M.install(p)
  local t = trace.now()
  util.notify("installing " .. p.name .. "...")

  local ok, out, note = git.clone_sync(p, lock.read()[p.name])
  if not ok then
    util.notify(p.name .. ": " .. out, vim.log.levels.ERROR)
    return false
  end
  if note then util.notify(p.name .. ": " .. note, vim.log.levels.WARN) end

  lock.write()
  trace.record({ at = t, kind = "install", name = p.name, took = trace.now() - t, where = p.url })
  return true
end

-- Per plugin the steps are strictly sequential (fetch -> checkout -> build);
-- different plugins run in parallel. Shell builds are async, so `make` never
-- freezes the editor.
function M.update_all()
  local list = {}
  for _, name in ipairs(state.order) do
    local p = state.plugins[name]
    if state.installed(p) and not pinned(p) then table.insert(list, p) end
  end
  if #list == 0 then return util.notify("nothing to update") end

  util.notify("checking " .. #list .. " plugin(s)...")
  local pending, changed, failed = #list, {}, {}

  local function done(p, err)
    if err then table.insert(failed, p.name .. ": " .. err) end
    pending = pending - 1
    if pending > 0 then return end

    lock.write()
    if #failed > 0 then
      util.notify("errors:\n" .. table.concat(failed, "\n"), vim.log.levels.ERROR)
    end
    util.notify(#changed == 0 and "everything is up to date"
      or ("updated: " .. table.concat(changed, ", ") .. " (restart Neovim)"))
  end

  for _, p in ipairs(list) do
    git.update(p, function(ok, out, did_change)
      if not ok then return done(p, out) end
      if not did_change then return done(p) end

      table.insert(changed, p.name)
      build.finish_async(p, function(bok, berr)
        done(p, not bok and ("build failed: " .. berr) or nil)
      end)
    end)
  end
end

function M.clean()
  local removed = {}
  for name, kind in vim.fs.dir(state.opt_dir) do
    if kind == "directory" and not state.plugins[name] then
      vim.fn.delete(state.opt_dir .. "/" .. name, "rf")
      table.insert(removed, name)
    end
  end
  lock.write(true)
  util.notify(#removed == 0 and "nothing to clean"
    or ("removed: " .. table.concat(removed, ", ")))
end

return M
