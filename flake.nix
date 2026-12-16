{
  description = "strava-cli: Rust CLI for the Strava API v3 (binary: strava)";

  nixConfig = {
    extra-substituters = [ "https://cache.nixos.org" "https://rogernavelsaker.cachix.org" ];
    extra-trusted-public-keys = [ "rogernavelsaker.cachix.org-1:n1DtzMNhA9Rz4Kg3xlXOi/KceULu8VrMbs9WXyMFQNQ=" ];
  };

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" ];
      forAllSystems = nixpkgs.lib.genAttrs systems;

      # Pin block: rewritten by update.sh. Keep one assignment per line.
      pin = {
        version = "0.1.0"; # Cargo.toml [package].version at rev
        rev = "1f22920653cf0a3ec69de76e2edac82290e65e4b";
        hash = "sha256-Ss9J4jNYNZ+6GchwlMED39TXdOXscnI72RbbFCpW53c=";
        cargoHash = "sha256-l/5J81BdsUJ5fK5/fo04pAo+w+dZMAgsyvrG8M1jS6o=";
      };

      packagesFor = system:
        let
          pkgs = import nixpkgs { inherit system; };
          strava-cli = pkgs.rustPlatform.buildRustPackage {
            pname = "strava-cli";
            inherit (pin) version cargoHash;
            src = pkgs.fetchFromGitHub {
              owner = "RogerNavelsaker";
              repo = "strava-cli";
              inherit (pin) rev hash;
            };
            # aws-lc-sys (via rustls) must build bundled AWS-LC, not a system one.
            nativeBuildInputs = [ pkgs.cmake ];
            dontUseCmakeConfigure = true;
            preBuild = "unset AWS_LC_SYS_USE_SYSTEM";
            # Tests run in the upstream repo's CI; the sandbox build only packages the binary.
            doCheck = false;
            meta = {
              description = "Rust CLI for the Strava API v3 with per-user OAuth profiles";
              homepage = "https://github.com/RogerNavelsaker/strava-cli";
              license = with pkgs.lib.licenses; [ mit asl20 ];
              mainProgram = "strava";
              platforms = pkgs.lib.platforms.linux;
            };
          };
        in { inherit strava-cli; };
    in {
      packages = forAllSystems (system:
        let p = packagesFor system; in p // { default = p.strava-cli; });

      apps = forAllSystems (system: {
        default = {
          type = "app";
          program = "${(packagesFor system).strava-cli}/bin/strava";
          meta.description = "Strava API v3 CLI";
        };
      });

      checks = forAllSystems (system:
        let
          pkgs = import nixpkgs { inherit system; };
          pkg = (packagesFor system).strava-cli;
        in {
          package = pkg;
          smoke = pkgs.runCommand "strava-cli-smoke" { nativeBuildInputs = [ pkgs.jq ]; } ''
            export HOME=$TMPDIR
            version=$(${pkg}/bin/strava --version)
            test "$version" = "strava ${pin.version}"
            ${pkg}/bin/strava --robot-mode api list | jq -e '.ok == true and (.data | type == "array" and length > 0 and all(.[]; (.id | type) == "string"))' >/dev/null
            touch $out
          '';
        });
    };
}
