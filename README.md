# rex-navigator.nvim

Move between Neovim windows and [Rex](https://www.superlogical.com/rex) panes with `Ctrl-h/j/k/l`.

![Ctrl-l moves from Neovim windows into a Rex shell; Ctrl-h, Ctrl-j and Ctrl-k move back through the editor splits](docs/assets/navigation.gif)

Requires Neovim 0.10+; tested with Rex 1.0.1 (API rev 31) and Rex CLI 0.1.0-preview.23.

## Install

Both halves are required (Neovim plugin and Rex companion). No Neovim plugin dependencies.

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

Add to `~/.config/rex/init.lua` **after** any existing `Ctrl-h/j/k/l` bindings:

```lua
local data = os.getenv('XDG_DATA_HOME') or (os.getenv('HOME') .. '/.local/share')
-- if using pack
local plugin = data .. '/nvim/site/pack/core/opt/rex-navigator.nvim'
-- if using lazy.nvim
-- local plugin = data .. '/nvim/lazy/rex-navigator.nvim'

local ok, err = pcall(function()
  dofile(plugin .. '/rex/navigator.lua').setup()
end)
if not ok then
  rex.log('warn', 'rex-navigator not loaded: ' .. tostring(err))
end
```

Validate and reload Rex (and restart Neovim if it was already open):

```sh
rex config check && rex config reload
```

Or use [Amber](https://github.com/rawnly/amber) instead, then run `amber install`:

```lua
amber.setup({
  plugins = {
    { 'baggiponte/rex-navigator.nvim', main = 'rex_navigator', opts = {} },
  },
})
```

See [custom paths and `XDG_DATA_HOME`](docs/appendix.md#custom-paths-and-xdg_data_home) for custom `XDG_DATA_HOME`/`NVIM_APPNAME` paths, and [Amber](docs/appendix.md#amber) for keeping both copies in sync.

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

For full details, see [docs/appendix.md](docs/appendix.md) or run `:help rex-navigator`:

- [How it works](docs/appendix.md#how-it-works) and [Requirements](docs/appendix.md#requirements)
- [Install notes](docs/appendix.md#install-notes) (`vim-tmux-navigator`, [custom paths / `XDG_DATA_HOME`](docs/appendix.md#custom-paths-and-xdg_data_home), [Amber](docs/appendix.md#amber))
- [Commands, Lua API & companion actions](docs/appendix.md#commands-and-lua-api)
- [Limitations](docs/appendix.md#limitations)
- [Troubleshooting](docs/appendix.md#troubleshooting)

For tests and local development, see [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE). Inspired by [vim-tmux-navigator](https://github.com/christoomey/vim-tmux-navigator).
