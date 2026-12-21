#!/bin/sh
# Usage: bytes_at.sh <file> <offset> <hex bytes>
# Fails unless <file> holds <hex bytes> (e.g. "55 46 32 0a") at byte <offset>
# (decimal or 0x-prefixed). POSIX sh + od only.
set -eu
file=$1
offset=$(printf '%d' "$2")
want=$(echo "$3" | tr 'A-F' 'a-f')
count=$(echo "$want" | wc -w | tr -d ' ')
got=$(od -An -tx1 -v -j "$offset" -N "$count" "$file" | tr -s ' \n' ' ' | sed 's/^ //; s/ $//')
if [ "$got" != "$want" ]; then
  echo "FAIL: $file @ $2: got '$got', want '$want'" >&2
  exit 1
fi
echo "ok: $file @ $2 = $want"
