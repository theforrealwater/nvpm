-- helptags and the optional `build` hook (shell string, ":VimCmd", or function).
--
-- Lua-function and :VimCmd hooks need the plugin on 'runtimepath' with its
-- plugin/ files sourced (":TSUpdate" only exists after that), so they go through
-- loader.load first. That marks the plugin loaded, even if it is lazy = true,
-- and is recorded in :Nvpm log as a "build" event. Shell hooks run in the
-- plugin directory and need no loading.
local git = require("nvpm.git")
local loader = require("nvpm.loader")

local M = {}

-- calls cb(ok, err) once; synchronously when `sync`, otherwise shell hooks are async
local function run_hook(p, sync, cb)
  local b = p.build
  if not b then return cb(true) end

  if type(b) == "string" and b:sub(1, 1) ~= ":" then
    local cmd = { vim.o.shell, vim.o.shellcmdflag, b }
    if sync then return cb(git.run_sync(cmd, p.dir)) end
    return git.run(cmd, p.dir, cb)
  end

  if not loader.load(p.name, "build", "build hook") then
    return cb(false, "could not load the plugin to run its build hook")
  end
  local ok, err
  if type(b) == "function" then
    ok, err = pcall(b, p)
  else
    ok, err = pcall(vim.cmd, b:sub(2))
  end
  cb(ok, ok and "" or tostring(err))
end

local function helptags(p)
  pcall(vim.cmd, "silent! helptags " .. vim.fn.fnameescape(p.dir .. "/doc"))
end

-- First install, inside add(): blocking, so the next line of config can rely on it.
function M.finish_sync(p)
  helptags(p)
  local rok, rerr
  run_hook(p, true, function(ok, err) rok, rerr = ok, err end)
  return rok, rerr
end

-- :Nvpm update: never blocks the UI. cb(ok, err) fires after the build ends.
function M.finish_async(p, cb)
  helptags(p)
  run_hook(p, false, cb)
end

return M
