# Shared helpers for bats tests.
# shellcheck shell=bash

REPO_ROOT="$(cd "$(dirname "${BATS_TEST_FILENAME}")/.." && pwd)"
export REPO_ROOT
TEMPLATE="$REPO_ROOT/template"
export TEMPLATE

# Make a bare "origin" and a clone with one commit pushed. Sets ORIGIN and WORK.
make_repo_pair() {
  ORIGIN="$BATS_TEST_TMPDIR/origin.git"
  WORK="$BATS_TEST_TMPDIR/work"
  git init -q --bare "$ORIGIN"
  git clone -q "$ORIGIN" "$WORK" 2>/dev/null
  (cd "$WORK" && echo hello > README.md && git add README.md && git commit -q -m init && git push -q -u origin HEAD 2>/dev/null)
  export ORIGIN WORK
}
