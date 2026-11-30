#!/usr/bin/env bash
set -euo pipefail

if [[ "$#" -eq 0 ]]; then
  open "hydrogen://new"
else
  open -a Hydrogen -- "$@"
fi
