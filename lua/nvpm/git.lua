-- git helpers. Installed plugins always sit on a detached HEAD, which is
-- what makes the lockfile simple: one commit per plugin.
local M = {}

local function result(r)
  return r.code == 0, vim.trim((r.stdout or "") .. (r.stderr or ""))
end

function M.run(cmd, cwd, cb) -- async
  vim.system(cmd, { cwd = cwd, text = true }, vim.schedule_wrap(function(r)
    cb(result(r))
  end))
end

function M.run_sync(cmd, cwd)
  return result(vim.system(cmd, { cwd = cwd, text = true }):wait())
end

function M.head(p)
  local ok, out = M.run_sync({ "git", "rev-parse", "HEAD" }, p.dir)
  return ok and out or nil
end

-- Clone without checking anything out, then check out exactly one revision, so a
-- locked commit is never preceded by a checkout of the default branch.
-- Precedence: commit/tag option > lockfile commit (`rev`) > branch tip > default branch.
-- Returns ok, output, note (note is set when the locked commit was unavailable).
function M.clone_sync(p, rev)
  vim.fn.mkdir(vim.fs.dirname(p.dir), "p")
  local ok, out = M.run_sync({ "git", "clone", "--no-checkout", "--filter=blob:none", p.url, p.dir })
  if not ok then return false, out end

  local tip = "origin/" .. (p.branch or "HEAD")
  local pinned = p.commit or p.tag
  local ref = pinned or rev

  if not ref then
    return M.run_sync({ "git", "checkout", "--detach", tip }, p.dir)
  end

  local cok, cout = M.run_sync({ "git", "checkout", "--detach", ref }, p.dir)
  if cok or pinned then return cok, cout end

  -- the locked commit is gone upstream (force-push?): use the latest instead
  local fok, fout = M.run_sync({ "git", "checkout", "--detach", tip }, p.dir)
  return fok, fout, ("locked commit %s not found, used latest"):format(ref:sub(1, 7))
end

-- cb(ok, output, changed)
function M.update(p, cb)
  local before = M.head(p)
  M.run({ "git", "fetch", "--tags", "origin" }, p.dir, function(ok, out)
    if not ok then return cb(false, out) end
    local target = "origin/" .. (p.branch or "HEAD")
    M.run({ "git", "checkout", "--detach", target }, p.dir, function(ok2, out2)
      if not ok2 then return cb(false, out2) end
      cb(true, out2, M.head(p) ~= before)
    end)
  end)
end

return M
