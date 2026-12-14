# rex-navigator.nvim — Appendix

Reference details for [README.md](../README.md). Most Neovim-side behavior is also documented in `:help rex-navigator`.

## How it works

Rex forwards `Ctrl-h/j/k/l` when the foreground process (or its process group, checked via `ps` only in raw mode) is Neovim. Neovim tries `wincmd h/j/k/l` first and calls the Rex CLI only at an editor edge, so split-based explorers like Neo-tree need no extra integration. The first edge hop starts a persistent `rex do` helper that saves ~15 ms per later hop, exits with Neovim, and falls back to one-off `rex do` if unavailable; CLI calls use a bounded timeout and never start a Rex server.

## Requirements

- **Rex APIs:** Lua custom actions, `pane.send_key`, `session.focus_direction`, terminal process inspection, `rex.exec`, and `rex do -b "$REX_BLOCK"` without `-s` (verified with Rex 1.0.1 API rev 31 / CLI 0.1.0-preview.23; Remote Control is not needed).
- **CLI discovery order:** `rex_cmd` → `$REX_BIN_DIR/rex` → `rex` on `PATH`.
- **Wrapper detection:** macOS `ps` or procps on the Rex server's `PATH` (BusyBox may lack required flags; Linux is unverified end to end).

## Install notes

With other plugin managers, add this repository to Neovim's `runtimepath` and call `require('rex-navigator').setup()`. Commands and `<Plug>` mappings are defined on load even without `setup()`, navigating only Neovim windows outside Rex.

### Coexisting with vim-tmux-navigator

Gate [vim-tmux-navigator](https://github.com/christoomey/vim-tmux-navigator) on `TMUX` so it does not compete outside tmux; last mapping wins, and nested multiplexers are unsupported:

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

### Custom paths and XDG_DATA_HOME

Rex may not inherit `XDG_DATA_HOME` or `NVIM_APPNAME` from your shell. Print the path inside Neovim:

```vim
" vim.pack
:lua print(vim.fn.stdpath('data') .. '/site/pack/core/opt/rex-navigator.nvim')
" lazy.nvim
:lua print(vim.fn.stdpath('data') .. '/lazy/rex-navigator.nvim')
```

Set `plugin` in `~/.config/rex/init.lua` to that path (or your local checkout). App-level Rex shortcut overrides take precedence over `init.lua`.

### Amber

- `main = 'rex_navigator'` is required because the repository name does not match the module name.
- Amber clones its own copy separately from your Neovim plugin manager — update both together (`amber update baggiponte/rex-navigator.nvim`) or pin the same `version` tag.
- Call `amber.setup` **after** existing `Ctrl-h/j/k/l` bindings; `opts` accepts the same options as `setup()` (e.g. `wrap = false`).

## Commands and Lua API

| Command / Plug mapping | Lua equivalent |
| --- | --- |
| `:RexNavigateLeft` / `<Plug>(RexNavigateLeft)` | `require('rex-navigator').navigate('h')` |
| `:RexNavigateDown` / `<Plug>(RexNavigateDown)` | `require('rex-navigator').navigate('j')` |
| `:RexNavigateUp` / `<Plug>(RexNavigateUp)` | `require('rex-navigator').navigate('k')` |
| `:RexNavigateRight` / `<Plug>(RexNavigateRight)` | `require('rex-navigator').navigate('l')` |

- `navigate(dir)` returns `true` when handled (including accepted or safely dropped stale Rex handoffs, even with no neighbor) and `false` in the command-line window, on a CLI/context error (with a warning), or at an edge outside Rex.
- Neovim's `wrap` and the companion's `wrap` are independent (editor edges vs. other Rex panes). Companion action names: `rex_navigate_left`, `rex_navigate_down`, `rex_navigate_up`, `rex_navigate_right`.

## Limitations

- **Normal and terminal modes only.** Insert mode is untouched; terminal navigation leaves terminal-input mode, and `terminal_passthrough` (`{ 'fzf' }` by default, or `function(buf)`) preserves `Ctrl-h/j/k/l` for matching terminal buffers.
- **Process-based detection.** The `ps` fallback (for shell launchers without `exec`) runs only in raw mode — shells at a prompt skip it — adding ~20 ms. A Neovim without this plugin (e.g. `nvim --clean`) still receives forwarded keys but cannot hand focus back.
- **Unsupported:** nested multiplexers (tmux inside or around Rex), SSH-hosted Neovim, plain Vim, and `vim-tmux-navigator` extras (previous-pane toggle, auto-save, zoom preservation).

## Troubleshooting

Start with `:checkhealth rex-navigator` inside a Rex pane, and `rex config check` for the companion.

- **Stops at an editor edge:** verify Neovim inherited `REX_BLOCK` (open a fresh Rex pane; `REX_SESSION` is unused) and that the CLI reported by `:checkhealth` supports `rex do -b` without `-s`.
- **Skips Neovim windows and jumps straight to Rex:** run `:RexNavigateRight` with a split to the right to isolate the Neovim half; check `:verbose nmap <C-l>` (expected `<Plug>(RexNavigateRight)`); verify companion load order, app-level Rex shortcuts, `rex config check && rex config reload`, and `ps` on Rex's `PATH` if using a launcher.
- **CLI not on `PATH`:** set an absolute `rex_cmd` in `setup()` (overrides CLI discovery, not server connectivity).
