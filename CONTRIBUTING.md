# Contributing

## Tests

From the repository root:

```sh
nvim --headless -u NONE -l tests/run.lua
```

CI runs them on the oldest supported Neovim (0.10) and the current one.

## Changelog

Add a line under `## [Unreleased]` in [CHANGELOG.md](CHANGELOG.md) for every
user-visible change, in the section that fits (Added, Changed, Fixed, Removed),
with a link to the pull request.

## Releasing

1. Rename `## [Unreleased]` in `CHANGELOG.md` to `## [X.Y.Z] - YYYY-MM-DD`,
   add a fresh empty `## [Unreleased]` above it, and update the links at the
   bottom.
2. Set `version` in `lua/rex-navigator/init.lua` to `X.Y.Z`.
3. Merge that, then tag the merge commit and push the tag:

   ```sh
   git tag vX.Y.Z && git push origin vX.Y.Z
   ```

The release workflow checks that the tag matches the version and has a
changelog section, runs the tests, and publishes a GitHub release whose notes
are that section. `scripts/check-version.sh vX.Y.Z` runs the same check
locally.
