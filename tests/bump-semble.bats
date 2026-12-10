#!/usr/bin/env bats

setup() {
  SCRIPT="bash ${BATS_TEST_DIRNAME}/../scripts/bump-semble.sh"
  ROOT="$(mktemp -d)"
  cat >"$ROOT/flake.nix" <<'NIX'
    semble-src = {
      url = "github:MinishLab/semble/v0.7.2";
      flake = false;
    };
NIX
  cat >"$ROOT/semble.nix" <<'NIX'
  version = "0.7.2";
  env.SETUPTOOLS_SCM_PRETEND_VERSION = "0.7.2";
NIX
  cat >"$ROOT/SPEC.md" <<'MD'
- semble version: pinned in semble.nix (currently 0.7.2)
MD
}

teardown() {
  rm -rf "$ROOT"
}

@test "prints the pinned version" {
  run $SCRIPT --current "$ROOT"
  [ "$status" -eq 0 ]
  [ "$output" = "0.7.2" ]
}

@test "rewrites flake.nix, semble.nix and SPEC.md" {
  run $SCRIPT v0.8.0 "$ROOT"
  [ "$status" -eq 0 ]
  grep -q 'github:MinishLab/semble/v0.8.0"' "$ROOT/flake.nix"
  grep -q 'version = "0.8.0";' "$ROOT/semble.nix"
  grep -q 'SETUPTOOLS_SCM_PRETEND_VERSION = "0.8.0";' "$ROOT/semble.nix"
  grep -q 'currently 0.8.0)' "$ROOT/SPEC.md"
  ! grep -rq '0\.7\.2' "$ROOT"
}

@test "accepts a tag without the v prefix" {
  run $SCRIPT 0.8.0 "$ROOT"
  [ "$status" -eq 0 ]
  grep -q 'semble/v0.8.0"' "$ROOT/flake.nix"
}

@test "exits 10 and changes nothing when already pinned" {
  run $SCRIPT v0.7.2 "$ROOT"
  [ "$status" -eq 10 ]
  grep -q 'semble/v0.7.2"' "$ROOT/flake.nix"
}

@test "rejects a malformed tag" {
  run $SCRIPT 'v1; rm -rf /' "$ROOT"
  [ "$status" -eq 2 ]
  grep -q 'semble/v0.7.2"' "$ROOT/flake.nix"
}

@test "rejects a prerelease tag" {
  run $SCRIPT v0.8.0rc1 "$ROOT"
  [ "$status" -eq 2 ]
}
