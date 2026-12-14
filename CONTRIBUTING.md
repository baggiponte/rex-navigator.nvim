# Contributing

## Tests

Tests run offline without plugins or a live Rex server:

```sh
nvim --headless -u NONE -l tests/run.lua
stylua --check lua plugin rex tests
```

If you edit `rex/`, point `~/.config/rex/init.lua` at your local checkout and run `rex config check`.

## Pull requests

PRs are squash-merged and their titles generate the release notes. Use [Conventional Commits](https://www.conventionalcommits.org/) (`feat:`, `fix:`, `perf:`, `docs:`, `chore:`).
