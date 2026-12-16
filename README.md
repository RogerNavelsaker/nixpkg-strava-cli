# nixpkg-strava-cli

Nix packaging for [`strava-cli`](https://github.com/RogerNavelsaker/strava-cli), a Rust CLI for the Strava API v3 (binary: `strava`).

- Built with `rustPlatform.buildRustPackage` from `fetchFromGitHub` + `cargoHash` (same conventions as `nixpkg-grist-cli`).
- Pin lives in the `pin` block of `flake.nix` (`version`, `rev`, `hash`, `cargoHash`). Version comes from upstream `Cargo.toml`.
- `doCheck = false`: upstream's own CI runs `cargo test`.
- Outputs (x86_64-linux): `packages.{default,strava-cli}`, `apps.default`, `checks.{package,smoke}`.
  The smoke check asserts the pinned `strava --version` and validates `strava --robot-mode api list`, which reads the bundled registry without credentials or network access.

## Usage

```sh
nix run github:RogerNavelsaker/nixpkg-strava-cli -- --version
nix run github:RogerNavelsaker/nixpkg-strava-cli -- api list
nix build .#default
```

## Update the pin

```sh
./update.sh --dry-run   # show old -> new rev, change nothing
./update.sh             # move pin to upstream main head, refresh hash + cargoHash, rebuild, print diff
```

Idempotent: prints `up to date` when the pin already equals upstream `main`. Sync metadata: `.nixpkg-sync.json` (kind `git-head`).

## Development

`devenv shell` (or direnv via `.envrc`), then `nix flake check`.
