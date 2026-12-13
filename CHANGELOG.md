# Changelog

All notable changes to rex-navigator.nvim are listed here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html). Each release's
section becomes its GitHub release notes.

## [Unreleased]

## [0.1.0] - 2026-12-13

First tagged release. Tested with Neovim 0.10 and 0.13, and Rex 1.0.1 (API revision 31).

### Added

- Ctrl-h/j/k/l move through Neovim windows first, then hand off to the
  neighboring Rex pane at the editor's edge. A Rex companion does the reverse
  from any other pane.
- `:checkhealth rex-navigator` checks the Neovim version, `setup()`,
  `REX_BLOCK`, the Rex CLI and who owns the Ctrl mappings. It also shows the
  plugin version.
- `terminal_passthrough` option: a list of filetypes, or a function, for
  terminal buffers that keep their own Ctrl-h/j/k/l, such as pickers or
  lazygit in a float. The default stays `{ 'fzf' }`.
  ([#10](https://github.com/baggiponte/rex-navigator.nvim/pull/10))
- Load the Rex companion with [Amber](https://github.com/rawnly/amber), the
  plugin manager for Rex:
  `{ 'baggiponte/rex-navigator.nvim', main = 'rex_navigator' }`.
  ([#17](https://github.com/baggiponte/rex-navigator.nvim/pull/17))
- Install instructions for Neovim's built-in `vim.pack`.
  ([#2](https://github.com/baggiponte/rex-navigator.nvim/pull/2))

### Changed

- Navigating from a shell pane no longer scans every process with `ps -A`
  when the foreground program keeps terminal signals on. It drops from about
  74 ms to 1 ms per key press. ([#12](https://github.com/baggiponte/rex-navigator.nvim/pull/12),
  [#13](https://github.com/baggiponte/rex-navigator.nvim/pull/13))
- Neovim keeps one `rex do` helper running for edge handoffs, instead of
  starting a new process on every jump. Jumps drop from about 38 ms to 1.7 ms
  after the first one. ([#11](https://github.com/baggiponte/rex-navigator.nvim/pull/11))

### Fixed

- Navigation works on Rex servers that set `REX_BLOCK` but no longer set
  `REX_SESSION`. Before, it stopped silently at the edge of Neovim. Thanks
  [@RicardoRyn](https://github.com/RicardoRyn).
  ([#16](https://github.com/baggiponte/rex-navigator.nvim/pull/16), fixes
  [#15](https://github.com/baggiponte/rex-navigator.nvim/issues/15))
- Keys forwarded by the companion go to the pane they came from, even if
  focus changes in between.
  ([#13](https://github.com/baggiponte/rex-navigator.nvim/pull/13))
- Moving out of panes that aren't running Neovim uses
  `session.focus_direction`. ([#4](https://github.com/baggiponte/rex-navigator.nvim/pull/4))

[Unreleased]: https://github.com/baggiponte/rex-navigator.nvim/compare/v0.1.0...HEAD
[0.1.0]: https://github.com/baggiponte/rex-navigator.nvim/releases/tag/v0.1.0
