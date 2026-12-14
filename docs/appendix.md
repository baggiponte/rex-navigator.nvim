# rex-navigator.nvim — Appendix

Reference details for [README.md](../README.md). Most Neovim-side behavior is also documented in `:help rex-navigator`.

## How it works

```text
                      One Rex tab
+---------------------------------------+-------------+
|                Neovim                 |    shell    |
| +-----------+-----------+-----------+ |             |
| | file tree | editor A  | editor B  | |             |
| +-----------+-----------+-----------+ |             |
+---------------------------------------+-------------+
```

- **Ctrl-l:** file tree → editor A → editor B → Rex shell.
- **Ctrl-h:** back through the same layout, in reverse.

Rex decides whether to forward each navigation key to Neovim. Neovim tries `wincmd h/j/k/l` first and calls the Rex CLI only when there is no editor window in that direction. No special integration with Neo-tree or other split-based file explorers is required.

**Both halves are required.** Installing only the Neovim plugin cannot stop Rex from intercepting the keys.

The CLI is used only at editor edges, with a bounded timeout, and will not start a Rex server if none is running. The first edge hop starts one `rex do` helper that stays running for the rest of the Neovim session, so later hops skip process startup (about 15 ms each); it exits with Neovim. If the helper is unavailable, the plugin falls back to a one-off `rex do` per hop.

## Requirements

- Neovim **0.10+** (`vim.system`).
- Rex with Lua custom actions, `pane.send_key`, `session.focus_direction`, terminal process inspection, `rex.exec`, and `rex do` with session view/focus APIs. The CLI must resolve the session from `rex do -b "$REX_BLOCK"` without `-s`. Verified with Rex **1.0.1** (API revision 31) and Rex CLI **0.1.0-preview.23**; earlier CLI versions have not been verified for it.
- The Rex CLI, found through explicit `rex_cmd`, then `$REX_BIN_DIR/rex`, then `rex` on `PATH`.
- macOS `ps` or a compatible Linux `ps` (such as procps), available on the Rex server's `PATH` for wrapper detection. BusyBox variants may lack the required flags. Linux support has not yet been verified end to end.
- Both halves installed on the machine running Neovim and the Rex server.

No Neovim plugin dependencies. Rex Remote Control is **not** needed for keyboard use.

## Install notes

With Neovim 0.12's `vim.pack`, `vim.pack.add` installs the plugin on the next start but does not call `setup()` for you, so keep the explicit `require('rex-navigator').setup()` call. With [lazy.nvim](https://github.com/folke/lazy.nvim), open Neovim once and let it finish installing before configuring Rex.

With another plugin manager, add this repository to Neovim's runtime path, then call:

```lua
require('rex-navigator').setup()
```

Default Ctrl mappings activate only when `REX_BLOCK` is set to a nonempty value. They do not replace bindings outside Rex. Commands and `<Plug>` mappings are defined when the plugin loads, even without `setup()`; outside Rex they only navigate Neovim windows.

### Coexisting with vim-tmux-navigator

If you also use [vim-tmux-navigator](https://github.com/christoomey/vim-tmux-navigator), enable it only inside tmux so it does not install competing mappings in Rex or other terminals:

With `vim.pack`:

```lua
if vim.env.TMUX ~= nil and vim.env.TMUX ~= '' then
  vim.pack.add({ 'https://github.com/christoomey/vim-tmux-navigator' })
end
```

With `lazy.nvim`:

```lua
{
  'christoomey/vim-tmux-navigator',
  enabled = vim.env.TMUX ~= nil and vim.env.TMUX ~= '',
}
```

Each plugin checks its own environment: Rex uses `REX_BLOCK`; vim-tmux-navigator uses `TMUX`. Nested multiplexers are unsupported. Other plugins mapping the same keys can still override these mappings; the last mapping installed wins.

### Custom paths and XDG_DATA_HOME

**The Rex app may not inherit `XDG_DATA_HOME` from your shell.** If you set `XDG_DATA_HOME` in a shell profile or use `NVIM_APPNAME`, obtain the default plugin path inside Neovim:

```vim
" vim.pack
:lua print(vim.fn.stdpath('data') .. '/site/pack/core/opt/rex-navigator.nvim')
" lazy.nvim
:lua print(vim.fn.stdpath('data') .. '/lazy/rex-navigator.nvim')
```

Set `plugin` in `~/.config/rex/init.lua` to that printed absolute path. For a custom lazy.nvim root or a local checkout, use its actual plugin directory instead. Rex configuration cannot use Neovim's `vim.fn.stdpath`.

The `pcall` wrapper keeps a missing plugin from aborting the rest of your Rex configuration; inspect the warning in Rex's logs if it fails. App-level Rex shortcut overrides take precedence over `init.lua`.

### Amber

If you manage Rex plugins with [Amber](https://github.com/rawnly/amber), declare the companion as an Amber plugin instead of the `dofile` block. Set `main = 'rex_navigator'`, because the default derived from the repository name does not match:

```lua
local amber = dofile(os.getenv('HOME') .. '/.local/share/rex/amber/amber.lua')

amber.setup({
  plugins = {
    { 'baggiponte/rex-navigator.nvim', main = 'rex_navigator', opts = { wrap = true } },
  },
})
```

Then install it and reload Rex:

```sh
amber install
```

- Amber clones its own copy of this repository for Rex. You still install the Neovim plugin with your Neovim plugin manager, as in step 1 of [README.md](../README.md#install).
- The two copies update separately. Update both together (`amber update baggiponte/rex-navigator.nvim` and your Neovim plugin manager's update), or pin the same tag with `version` in both, so the Neovim and Rex halves match.
- `opts` takes the same options as the `dofile` call's `setup()`, such as `wrap = false`.
- Call `amber.setup` **after** any existing `Ctrl-h/j/k/l` bindings in your Rex config, like the `dofile` block.

## Commands and Lua API

| Command / Plug mapping | Lua equivalent |
| --- | --- |
| `:RexNavigateLeft` / `<Plug>(RexNavigateLeft)` | `require('rex-navigator').navigate('h')` |
| `:RexNavigateDown` / `<Plug>(RexNavigateDown)` | `require('rex-navigator').navigate('j')` |
| `:RexNavigateUp` / `<Plug>(RexNavigateUp)` | `require('rex-navigator').navigate('k')` |
| `:RexNavigateRight` / `<Plug>(RexNavigateRight)` | `require('rex-navigator').navigate('l')` |

`navigate` returns whether navigation was handled. A successful Rex call returns `true` even if Rex has no neighboring pane or a queued key was dropped because its source pane lost focus. It returns `false` in the command-line window, on a CLI/context error, or when no Neovim window exists outside Rex. Failed CLI calls produce a warning.

Neovim's `wrap` option and the companion's `wrap` option are separate: Neovim's option controls handoffs from an editor edge, while the companion's option (`dofile(plugin .. '/rex/navigator.lua').setup({ wrap = false })` or Amber `opts = { wrap = false }`) controls navigation starting in other Rex programs.

For custom Neovim keys, set `mappings = false` and map commands or Plug mappings:

```lua
vim.keymap.set('n', '<M-h>', '<Plug>(RexNavigateLeft)')
```

The companion still binds `Ctrl-h/j/k/l` by default. Its action names are `rex_navigate_left`, `rex_navigate_down`, `rex_navigate_up`, and `rex_navigate_right`.

## Limitations

- **Normal and terminal modes only.** Insert-mode keys are untouched. Terminal navigation leaves terminal-input mode; filetypes in `terminal_passthrough` (`{ 'fzf' }` by default, or a `function(buf)` returning `true`) keep their own `Ctrl-h/j/k/l`.
- **Detection is process-based.** The companion forwards keys when Rex's foreground process (or its process group, checked with `ps`) is Neovim, so shell launchers work without `exec`. The `ps` fallback runs only when the foreground program has the terminal in raw mode (a TUI, possibly a wrapped Neovim); shells at a prompt skip it. It adds about 20 ms to those keys. A Neovim without this plugin (for example `nvim --clean`) still receives the keys but cannot hand focus back.
- **Unsupported:** nested multiplexers (tmux inside or around Rex), SSH-hosted Neovim, plain Vim, and vim-tmux-navigator extras such as previous-pane toggling, auto-save, and zoom preservation.

## Troubleshooting

Start with `:checkhealth rex-navigator` inside a Rex pane. It checks the Neovim version, that `setup()` ran, `REX_BLOCK`, the Rex CLI, and who owns `Ctrl-h/j/k/l`. The Rex companion cannot be inspected from Neovim; `rex config check` covers that half.

### Navigation works between Neovim windows but stops at an editor edge

Make sure Neovim was started in a Rex pane and inherited `REX_BLOCK`. If it is missing, open a new Rex pane and start Neovim there. `REX_SESSION` is not needed. If the CLI rejects the block target, check that the executable reported by `:checkhealth` supports `rex do -b` without `-s`.

### Keys skip Neovim windows and go straight to Rex panes

1. Run `:RexNavigateRight` inside a Neovim layout that has a window to the right. If that works, the Neovim half is working; check the companion's load order and any app-level Rex shortcut overrides.
2. Check `:verbose nmap <C-l>` for another plugin or a buffer-local mapping that owns the key. The expected global target is `<Plug>(RexNavigateRight)`.
3. Run `rex config check` and `rex config reload` after changing the companion. If you use a launcher, make sure the Rex server can run `ps`.

### The CLI is not on PATH

The plugin first honors `rex_cmd`, then uses `$REX_BIN_DIR/rex`, then tries `rex` on `PATH`. Set an absolute `rex_cmd` if your Neovim environment does not inherit Rex's variables. This changes executable discovery, not server connectivity.

## Acknowledgements

[vim-tmux-navigator](https://github.com/christoomey/vim-tmux-navigator), by [Chris Toomey](https://github.com/christoomey) and its contributors, established the editor-first, multiplexer-at-the-edge navigation behavior that inspired this project. This is an independent Rex integration, not an official port or a claim of complete feature parity.
