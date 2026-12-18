-- nvpm-lock.json: one line per plugin, sorted by name, easy to diff.
-- Output is deterministic: names are sorted here and vim.json.encode only ever
-- sees single strings, never a table whose key order could vary.
local state = require("nvpm.state")
local git = require("nvpm.git")
local util = require("nvpm.util")

local M = {}

function M.read()
  local f = io.open(state.lock_path, "r")
  if not f then return {} end
  local s = f:read("*a")
  f:close()
  local ok, t = pcall(vim.json.decode, s)
  return (ok and type(t) == "table") and t or {}
end

-- Merges current commits into the file. Entries for plugins that haven't
-- been add()ed yet are kept (startup may be half-way through); `prune` drops them.
function M.write(prune)
  local data = M.read()
  if prune then
    for name in pairs(data) do
      if not state.plugins[name] then data[name] = nil end
    end
  end
  for name, p in pairs(state.plugins) do
    if state.installed(p) then
      local h = git.head(p)
      if h then data[name] = h end
    end
  end

  local names = vim.tbl_keys(data)
  table.sort(names)
  local lines = {}
  for _, n in ipairs(names) do
    table.insert(lines, ("  %s: %s"):format(vim.json.encode(n), vim.json.encode(data[n])))
  end

  local f = io.open(state.lock_path, "w")
  if not f then return util.notify("cannot write " .. state.lock_path, vim.log.levels.WARN) end
  f:write("{\n" .. table.concat(lines, ",\n") .. "\n}\n")
  f:close()
end

function M.restore()
  local data = M.read()
  local restored, failed = {}, {}
  for _, name in ipairs(state.order) do
    local p, sha = state.plugins[name], data[name]
    if sha and state.installed(p) and not (p.commit or p.tag) and git.head(p) ~= sha then
      local ok, out = git.run_sync({ "git", "checkout", "--detach", sha }, p.dir)
      table.insert(ok and restored or failed, ok and name or (name .. ": " .. out))
    end
  end
  if #failed > 0 then
    util.notify("restore errors:\n" .. table.concat(failed, "\n"), vim.log.levels.ERROR)
  end
  util.notify(#restored == 0 and "already matches the lockfile"
    or ("restored: " .. table.concat(restored, ", ") .. " (restart Neovim)"))
end

return M
