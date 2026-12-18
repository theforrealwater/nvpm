-- Paths and the plugin registry. Plugins live in Neovim's standard
-- pack/*/opt layout, so you can walk away from nvpm at any time.
--
-- A plugin record (see spec.lua) carries its own load state:
--   loaded  true once load() has run (successfully or not); never reset
--   failed  true if :packadd raised an error; reported once, not retried
local M = {}

M.root = vim.fn.stdpath("data") .. "/nvpm"
M.opt_dir = M.root .. "/pack/nvpm/opt"
M.lock_path = vim.fn.stdpath("config") .. "/nvpm-lock.json" -- commit this to your dotfiles

M.plugins = {} -- name -> record
M.order = {}   -- order of add() calls

function M.installed(p)
  return vim.uv.fs_stat(p.dir) ~= nil
end

return M
