#!/usr/bin/env bash
# Run every check: the calculator's unit tests, the headless spec and the
# Cmd-P pseudo-terminal test.
#
# Everything runs against throwaway XDG directories under $TMPDIR, so your
# real plugins, undo history and shada aren't touched. The first run installs
# the plugins from nvim-pack-lock.json into that directory (needs network).
#
#   tests/run.sh               stub tools only; nothing else is installed
#   tests/run.sh --with-tools  also make a virtualenv in the temp directory
#                              with beancount, beancount-lsp and debugpy at
#                              the versions in tests/tools/uv.lock (needs uv)
#                              to test the real language server and debugger
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo"
tmp="${TMPDIR:-/tmp}/my-nvim-tests"
mkdir -p "$tmp/config" "$tmp/data" "$tmp/state" "$tmp/cache"
ln -sfn "$repo" "$tmp/config/nvim"
export XDG_CONFIG_HOME="$tmp/config"
export XDG_DATA_HOME="$tmp/data"
export XDG_STATE_HOME="$tmp/state"
export XDG_CACHE_HOME="$tmp/cache"

if [ "${1:-}" = --with-tools ]; then
  # Brings a venv left by an earlier run up to date with the lockfile.
  UV_PROJECT_ENVIRONMENT="$tmp/tools" uv sync --quiet --locked --project "$repo/tests/tools"
  export TEST_TOOLS_VENV="$tmp/tools"
fi

echo '== python/test_beancalc.py'
python3 -m unittest discover -s "$repo/python"

echo '== tests/spec.lua'
nvim -u "$repo/init.lua" -l "$repo/tests/spec.lua"

echo '== tests/pty_test.py'
python3 "$repo/tests/pty_test.py"
