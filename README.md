# rex-navigator.nvim

Move between Neovim windows and [Rex](https://www.superlogical.com/rex) panes with `Ctrl-h/j/k/l`.

![Ctrl-l moves from Neovim windows into a Rex shell; Ctrl-h, Ctrl-j and Ctrl-k move back through the editor splits](docs/assets/navigation.gif)

Requires Neovim 0.10+; tested with Rex 1.0.1 (API rev 31) and Rex CLI 0.1.0-preview.23.

## Install

Install both the Neovim plugin and the Rex companion. No Neovim plugin dependencies.

### 1. Neovim plugin

With Neovim 0.12's [`vim.pack`](https://neovim.io/doc/user/pack.html#vim.pack):

```lua
vim.pack.add({ 'https://github.com/baggiponte/rex-navigator.nvim' })
require('rex-navigator').setup()
```

With [lazy.nvim](https://github.com/folke/lazy.nvim) (open Neovim once to finish installing before step 2):

```lua
{
  'baggiponte/rex-navigator.nvim',
  main = 'rex-navigator',
  lazy = false,
  opts = {},
}
```

Default mappings activate only inside Rex (`REX_BLOCK` set). See [install notes](docs/appendix.md#install-notes) for other plugin managers and coexisting with `vim-tmux-navigator`.

### 2. Rex companion

Add to `~/.config/rex/init.lua` (`%APPDATA%\rex\init.lua` on Windows) **after** any existing `Ctrl-h/j/k/l` bindings:

```lua
local is_windows = package.config:sub(1, 1) == "\\"
local sep = is_windows and "\\" or "/"

local data
if is_windows then
  local base = os.getenv("LOCALAPPDATA") or (os.getenv("USERPROFILE") .. "\\AppData\\Local")
  data = base .. "\\nvim-data"
else
  data = (os.getenv("XDG_DATA_HOME") or (os.getenv("HOME") .. "/.local/share")) .. "/nvim"
end

-- if using pack
local plugin = table.concat({ data, "site", "pack", "core", "opt", "rex-navigator.nvim" }, sep)
-- if using lazy.nvim
-- local plugin = table.concat({ data, "lazy", "rex-navigator.nvim" }, sep)

local ok, err = pcall(function()
  dofile(plugin .. "/rex/navigator.lua").setup()
end)
if not ok then
  rex.log("warn", "rex-navigator not loaded: " .. tostring(err))
end
```

Validate and reload Rex (and restart Neovim if it was already open):

```sh
rex config check && rex config reload
```

Or use [Amber](https://github.com/rawnly/amber) instead, then run `amber install`:

```lua
amber.setup({
  plugins = { 'baggiponte/rex-navigator.nvim' },
})
```

See the appendix for [custom `XDG_DATA_HOME` / `NVIM_APPNAME` paths](docs/appendix.md#custom-paths-and-xdg_data_home) and [keeping Amber in sync](docs/appendix.md#amber).

### 3. Verify

Run `:checkhealth rex-navigator` inside a Rex pane.

## Configuration

```lua
require('rex-navigator').setup({
  mappings = true, -- install Ctrl-h/j/k/l in normal mode
  terminal = true, -- also install terminal-mode navigation
  wrap = true,     -- wrap around Rex panes at the outer layout edge
  terminal_passthrough = { 'fzf' }, -- terminal filetypes (or function(buf)) that keep Ctrl-h/j/k/l
  -- rex_cmd = '/absolute/path/to/rex', -- override automatic CLI discovery
})
```

Pass `{ wrap = false }` to the Rex companion's `setup()` (or Amber `opts`) to disable Rex-side wrapping as well.
For custom keys, set `mappings = false` and map `<Plug>(RexNavigateLeft|Down|Up|Right)` or `:RexNavigate{Left,Down,Up,Right}`.

## Appendix

See [docs/appendix.md](docs/appendix.md) ([how it works](docs/appendix.md#how-it-works), [requirements](docs/appendix.md#requirements), [commands & Lua API](docs/appendix.md#commands-and-lua-api), [limitations](docs/appendix.md#limitations), [troubleshooting](docs/appendix.md#troubleshooting)) or `:help rex-navigator`. For tests and development, see [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). Inspired by [vim-tmux-navigator](https://github.com/christoomey/vim-tmux-navigator).
