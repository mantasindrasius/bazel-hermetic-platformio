#!/bin/sh
# Usage: contains_string.sh <file> <string>
# Fails unless the (binary) file contains <string>.
set -eu
if ! LC_ALL=C grep -a -q -F -- "$2" "$1"; then
  echo "FAIL: $1 does not contain '$2'" >&2
  exit 1
fi
echo "ok: $1 contains '$2'"
