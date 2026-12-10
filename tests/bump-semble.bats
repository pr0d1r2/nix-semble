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

@test "exits 10 and changes nothing when the tag is older than the pin" {
  run $SCRIPT v0.7.1 "$ROOT"
  [ "$status" -eq 10 ]
  grep -q 'semble/v0.7.2"' "$ROOT/flake.nix"
  grep -q 'version = "0.7.2";' "$ROOT/semble.nix"
}

@test "compares versions numerically, not lexically" {
  run $SCRIPT v0.10.0 "$ROOT"
  [ "$status" -eq 0 ]
  grep -q 'semble/v0.10.0"' "$ROOT/flake.nix"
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

@test "rewrites every pin in the repository's own files" {
  REPO="${BATS_TEST_DIRNAME}/.."
  cp "$REPO/flake.nix" "$REPO/semble.nix" "$REPO/SPEC.md" "$ROOT/"
  current=$($SCRIPT --current "$ROOT")
  run $SCRIPT 999.0.0 "$ROOT"
  [ "$status" -eq 0 ]
  run grep -qF "\"$current\"" "$ROOT/semble.nix"
  [ "$status" -eq 1 ]
  run grep -qF "semble/v$current\"" "$ROOT/flake.nix"
  [ "$status" -eq 1 ]
  ! grep -qF "currently $current)" "$ROOT/SPEC.md"
}

@test "exits 3 when a location no longer matches" {
  printf '%s\n' '- semble version: see semble.nix' >"$ROOT/SPEC.md"
  run $SCRIPT v0.8.0 "$ROOT"
  [ "$status" -eq 3 ]
  [[ "$output" == *"SPEC.md not rewritten to 0.8.0"* ]]
}

@test "exits 2 when semble.nix has no version" {
  printf '%s\n' '{ }' >"$ROOT/semble.nix"
  run $SCRIPT --current "$ROOT"
  [ "$status" -eq 2 ]
}
