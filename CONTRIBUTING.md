# Contributing

## Tests

From the repository root:

```sh
nvim --headless -u NONE -l tests/run.lua
```

CI runs them on the oldest supported Neovim (0.10) and the current one.

## Pull request titles

Pull requests are squash-merged, and their titles become the release notes.
Use [Conventional Commits](https://www.conventionalcommits.org/):

| Title | Release notes section | Next version |
| --- | --- | --- |
| `feat!:` or `fix!:` | Breaking changes | minor while below 1.0 |
| `feat:` | Features | minor |
| `perf:` | Performance | patch |
| `fix:` | Bug fixes | patch |
| `docs:` | Documentation | patch |
| `chore:`, `ci:`, `test:`, `refactor:`, `build:`, `style:` | left out | none |

## Releasing

[Release Drafter](https://github.com/release-drafter/release-drafter) keeps a
draft release up to date after every merge to `main`, with the next version
already filled in.

1. Open the draft on the
   [Releases page](https://github.com/baggiponte/rex-navigator.nvim/releases).
2. Fill in the Highlights section, for example speed-ups with numbers or
   which Rex versions it was tested with, or delete it.
3. Publish. GitHub creates the `vX.Y.Z` tag on `main`.
