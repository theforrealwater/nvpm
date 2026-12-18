-- A plain record of what happened and which line of YOUR config caused it.
local M = {}

local t0 = vim.uv.hrtime()
M.entries = {}

-- directory holding nvpm's own files; frames inside it are never "the caller"
local own_dir = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))
local MAX_DEPTH = 12

function M.now()
  return (vim.uv.hrtime() - t0) / 1e6
end

-- file:line of the first Lua frame outside nvpm, starting at level 3
-- (1 = this function, 2 = the nvpm function that called us). Stops after
-- MAX_DEPTH levels, so the cost is bounded no matter how deep the stack is.
-- Uses `source` (full path) rather than `short_src`, which Lua truncates.
function M.where()
  for level = 3, MAX_DEPTH do
    local i = debug.getinfo(level, "Sl")
    if not i then break end
    if i.what ~= "C" and i.source:sub(1, 1) == "@" then
      local path = i.source:sub(2)
      if not vim.startswith(path, own_dir .. "/") then
        return vim.fn.fnamemodify(path, ":~") .. ":" .. i.currentline
      end
    end
  end
  return "?"
end

function M.record(e)
  table.insert(M.entries, e)
end

function M.show()
  local lines = {
    "nvpm log  (q to close)",
    "",
    string.format("%9s  %-8s %-28s %8s  %s", "at", "event", "plugin", "took", "caused by"),
  }
  for _, e in ipairs(M.entries) do
    table.insert(lines, string.format("%7.1fms  %-8s %-28s %6.1fms  %s",
      e.at, e.kind, e.name, e.took or 0, e.where or ""))
  end
  vim.cmd("botright new")
  local buf = vim.api.nvim_get_current_buf()
  vim.bo[buf].buftype, vim.bo[buf].bufhidden, vim.bo[buf].swapfile = "nofile", "wipe", false
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer = buf })
end

return M
