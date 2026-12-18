# nvpm

A small plugin manager for Neovim 0.10+ that adds almost nothing on top of Neovim.
Your config stays ordinary Lua: you call `require("nvpm").add(...)`, then use the
plugin on the next line.

```lua
local nvpm = require("nvpm")

nvpm.add("nvim-lua/plenary.nvim")
nvpm.add("folke/tokyonight.nvim")
vim.cmd.colorscheme("tokyonight")

nvpm.add("nvim-treesitter/nvim-treesitter", { build = ":TSUpdate" })
require("nvim-treesitter.configs").setup({ highlight = { enable = true } })

nvpm.add("lewis6991/gitsigns.nvim")
require("gitsigns").setup()
```

No `setup()` for nvpm itself, no nested tables, no `opts` merging.

## Install

Paste this at the top of your `init.lua`. It clones nvpm on first run, then every
snippet in this README works:

```lua
local path = vim.fn.stdpath("data") .. "/nvpm/bootstrap/nvpm"
if not vim.uv.fs_stat(path) then
  vim.fn.system({ "git", "clone", "--depth=1", "https://github.com/theforrealwater/nvpm", path })
end
vim.opt.rtp:prepend(path)
local nvpm = require("nvpm")
```

nvpm lives in `bootstrap/`, outside the
`pack/` tree it manages, so `:Nvpm clean` can never delete it. To update nvpm itself:
`git -C ~/.local/share/nvim/nvpm/bootstrap/nvpm pull`.

## Lazy loading is just Lua

Mark a plugin `lazy = true` and it is installed but not loaded. Load it from your own
keymap, command or autocmd, using the Neovim APIs you already know:

```lua
nvpm.add("nvim-telescope/telescope.nvim", { lazy = true })

vim.keymap.set("n", "<leader>ff", function()
  nvpm.load("telescope.nvim")
  require("telescope.builtin").find_files()
end)
```

`nvpm.load()` is idempotent. Call it from a keymap, or from an autocmd without
`once = true`: after the first call it is a single table lookup that doesn't run
`:packadd`, doesn't walk the stack, and doesn't add anything to `:Nvpm log`.
(This matters because a second `:packadd` of the same plugin sources its `plugin/`
files a second time.) A plugin whose load raises an error is reported once and
not retried.

## The only options

| Option | Meaning |
|---|---|
| `tag`, `branch`, `commit` | Pin a version (tag/commit pinned plugins skip `update`) |
| `build` | Shell command, `":VimCmd"`, or a Lua function; runs after install and update |
| `lazy` | Install but don't load; call `nvpm.load(name)` yourself |
| `name` | Override the directory name |

Unknown options produce a warning instead of being silently ignored. `"user/repo"` means
GitHub; a full URL (`https://`, `ssh://`, `git@`, `file://`) or an absolute path is used as given.

### How `build` runs

- **`":TSUpdate"` and Lua functions** need the plugin on `runtimepath` with its
  `plugin/` files sourced, so nvpm loads the plugin first, even with `lazy = true`.
  The plugin stays loaded and `:Nvpm log` shows a `build` event.
- **Shell strings** (`"make"`) run inside the plugin directory and need no loading.
- On first install, inside `add()`, the build is blocking, so the next line of your
  config can rely on its output.
- On `:Nvpm update`, each plugin runs fetch, then checkout, then build, strictly in that
  order. Plugins run in parallel and shell builds are async, so a slow `make` never
  freezes the editor.

## Commands

| Command | Does |
|---|---|
| `:Nvpm update` | Fetch new versions (the only thing that touches the network besides first install) |
| `:Nvpm restore` | Check out the commits in the lockfile |
| `:Nvpm clean` | Delete plugins no longer in your config |
| `:Nvpm list` | Status and commit of each plugin |
| `:Nvpm log` | What happened, when, and which line of your config caused it |
| `:Nvpm load <name>` | Load a lazy plugin by hand |

`:Nvpm log` answers "why did this load?":

```
       at  event    plugin                         took  caused by
    0.4ms  add      plenary.nvim                  1.1ms  ~/.config/nvim/init.lua:3
    1.9ms  lazy     telescope.nvim                0.0ms  ~/.config/nvim/init.lua:9
 4210.5ms  load     telescope.nvim                2.3ms  ~/.config/nvim/init.lua:12
```

"Caused by" is the first Lua frame outside nvpm, found by walking at most 12 stack levels
(about 1.5 microseconds per `add()`).

## Design rules

- **Execution order is file order.** `add()` installs if needed (blocking, on first run only),
  loads, and returns. Nothing is deferred behind your back.
- **`:packadd`, not `:packadd!`.** Plain `:packadd` sources a plugin's `plugin/` files immediately,
  even while `init.lua` is still running, so the plugin is ready on the next line.
  `:packadd!` defers sourcing until after startup, and never sources at all if called later.
- **No update checker.** Nothing runs in the background and nothing notifies you on startup.
- **Standard layout.** Plugins sit in `pack/nvpm/opt/<name>` and load via `:packadd`.
  Removing nvpm means replacing `add()` calls with `packadd`, or with `vim.pack` if you have it.
- **Lockfile.** `nvpm-lock.json` lives in your config dir (commit it): one sorted line per plugin,
  byte-identical when nothing changed. Plugins sit on a detached HEAD at the locked commit.
  On a new machine `add()` clones without checking anything out, then checks out the locked
  commit directly. If that commit no longer exists upstream you get a warning and the latest.
  Precedence: `commit`/`tag` option, then lockfile, then `branch` tip, then default branch.
- **Not a distribution.** There are no presets or defaults to configure.

## Layout

```
lua/nvpm/
├── init.lua       public API: add, load, update, clean, restore, list, log
├── spec.lua       add() arguments to plugin record; warns on unknown options
├── installer.lua  blocking install, async update, clean
├── loader.lua     idempotent :packadd plus a log entry
├── git.lua        clone, fetch, detached checkout
├── lock.lua       nvpm-lock.json read / write / restore
├── build.lua      helptags and build hooks
├── trace.lua      the event log behind :Nvpm log
├── commands.lua   :Nvpm
├── state.lua      paths, registry, per-plugin loaded/failed flags
└── util.lua       notify
```

## Trade-offs

- There are no built-in `event` / `cmd` / `keys` triggers; you write the autocmd yourself.
- There is no dependency resolution: add dependencies yourself, above the plugin that needs them.
- First-run install blocks startup while cloning.
- A `lazy = true` plugin with a `:Command` or function `build` gets loaded when it is built.
