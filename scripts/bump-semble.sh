#!/usr/bin/env bash
# Usage: bump-semble.sh <tag> [root]   rewrite the three version locations
#        bump-semble.sh --current [root]   print the pinned version
# Exit: 0 bumped, 10 pin already at or past the tag, 2 bad input, 3 a location did not match.
set -euo pipefail

arg="${1:-}"
root="${2:-.}"

current=$(sed -nE 's/^[[:space:]]*version = "([^"]+)";$/\1/p' "$root/semble.nix")
if [ -z "$current" ]; then
  echo "bump-semble: no version in $root/semble.nix" >&2
  exit 2
fi

if [ "$arg" = "--current" ]; then
  echo "$current"
  exit 0
fi

new="${arg#v}"
if ! [[ "$new" =~ ^[0-9]+(\.[0-9]+)*$ ]]; then
  echo "bump-semble: unsupported tag '$arg'" >&2
  exit 2
fi

# Only move forward: "latest" can be older than the pin (a backport release,
# or a pin bumped by hand before its release was published).
newest=$(printf '%s\n%s\n' "$current" "$new" | sort -V | tail -n 1)
if [ "$newest" = "$current" ]; then
  exit 10
fi

sed -E -i.bak "s|(github:MinishLab/semble/v)[0-9.]+\"|\1${new}\"|" "$root/flake.nix"
sed -E -i.bak \
  -e "s|^([[:space:]]*version = \")[^\"]+(\";)$|\1${new}\2|" \
  -e "s|(SETUPTOOLS_SCM_PRETEND_VERSION = \")[^\"]+(\";)|\1${new}\2|" \
  "$root/semble.nix"
sed -E -i.bak "s|(currently )[0-9][0-9.]*\)|\1${new})|" "$root/SPEC.md"
rm -f "$root/flake.nix.bak" "$root/semble.nix.bak" "$root/SPEC.md.bak"

# A pattern that stops matching (a reformatted file) must not pass as a bump:
# the workflow would open a PR whose pins disagree.
for check in \
  "flake.nix:github:MinishLab/semble/v${new}\"" \
  "semble.nix:version = \"${new}\";" \
  "semble.nix:SETUPTOOLS_SCM_PRETEND_VERSION = \"${new}\";" \
  "SPEC.md:currently ${new})"; do
  if ! grep -qF -- "${check#*:}" "$root/${check%%:*}"; then
    echo "bump-semble: ${check%%:*} not rewritten to ${new}" >&2
    exit 3
  fi
done
