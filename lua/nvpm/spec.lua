-- Turns add("user/repo", opts) into a plugin record.
-- Only six options exist. Unknown ones produce a warning instead of being ignored.
local state = require("nvpm.state")
local util = require("nvpm.util")

local M = {}

local ALLOWED = { name = true, tag = true, branch = true, commit = true, build = true, lazy = true }

local function name_from(src)
  return (src:gsub("/+$", ""):match("([^/]+)$"):gsub("%.git$", ""))
end

-- "user/repo" means GitHub; anything with a scheme (https://, file://, ssh://),
-- a git@ address, or an absolute path is used as given.
local function url_from(src)
  if src:match("^%a[%w+.-]*://") or src:match("^git@") or src:sub(1, 1) == "/" then
    return src
  end
  return "https://github.com/" .. src .. ".git"
end

-- returns record, is_new
function M.register(src, opts)
  assert(type(src) == "string", 'nvpm.add expects a string like "user/repo"')
  opts = opts or {}

  for k in pairs(opts) do
    if not ALLOWED[k] then
      util.notify(("%s: unknown option '%s' (valid: build, branch, commit, lazy, name, tag)")
        :format(src, k), vim.log.levels.WARN)
    end
  end

  local name = opts.name or name_from(src)
  if state.plugins[name] then return state.plugins[name], false end

  local p = {
    name = name,
    url = url_from(src),
    dir = state.opt_dir .. "/" .. name,
    tag = opts.tag,
    branch = opts.branch,
    commit = opts.commit,
    build = opts.build,
    lazy = opts.lazy == true,
    loaded = false,
  }
  state.plugins[name] = p
  table.insert(state.order, name)
  return p, true
end

return M
