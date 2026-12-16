#!/usr/bin/env bash
# Move the flake.nix pin to upstream main head and refresh hashes. Idempotent.
# Usage: ./update.sh [--dry-run]   (dry run: report only, edit nothing)
set -euo pipefail
cd "$(dirname "$0")"

repo=RogerNavelsaker/strava-cli
dry=0; [[ "${1:-}" == "--dry-run" ]] && dry=1

old_rev=$(sed -nE 's/^ *rev = "([0-9a-f]{40})";.*/\1/p' flake.nix)
new_rev=$(git ls-remote "https://github.com/$repo.git" refs/heads/main | cut -f1)
[[ -n "$new_rev" ]] || { echo "cannot resolve upstream main" >&2; exit 1; }

version=$(curl -fsSL "https://raw.githubusercontent.com/$repo/$new_rev/Cargo.toml" \
  | sed -nE '/^\[package\]/,/^\[/ s/^version = "(.*)"/\1/p' | head -n1)
[[ -n "$version" ]] || { echo "cannot read version from Cargo.toml" >&2; exit 1; }

if [[ "$old_rev" == "$new_rev" ]] && ! grep -q 'fakeHash' flake.nix; then
  echo "up to date: $new_rev (version $version)"; exit 0
fi
echo "pin: ${old_rev:-none} -> $new_rev (version $version)"
(( dry )) && { echo "dry run: no changes written"; exit 0; }

hash=$(nix flake prefetch "github:$repo/$new_rev" --json | jq -r .hash)
sed -i -E \
  -e "s|^( *version = )\"[^\"]*\";|\1\"$version\";|" \
  -e "s|^( *rev = )\"[0-9a-f]{40}\";|\1\"$new_rev\";|" \
  -e "s|^( *hash = ).*;|\1\"$hash\";|" \
  -e "s|^( *cargoHash = ).*;|\1nixpkgs.lib.fakeHash;|" flake.nix
git add -N flake.nix >/dev/null 2>&1 || true

log=$(nix build .#strava-cli --no-link 2>&1 || true)
cargo_hash=$(sed -nE 's/^ *got: *(sha256-[A-Za-z0-9+\/=]+).*/\1/p' <<<"$log" | head -n1)
[[ -n "$cargo_hash" ]] || { echo "cargoHash not found; build log tail:" >&2; tail -n 20 <<<"$log" >&2; exit 1; }
sed -i -E "s|^( *cargoHash = ).*;|\1\"$cargo_hash\";|" flake.nix

nix build .#strava-cli --no-link
echo "--- diff summary"
git --no-pager diff --stat -- flake.nix
git --no-pager diff -U0 -- flake.nix | grep -E '^[+-] ' || true
