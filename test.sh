#!/bin/sh
# Static checks, then every simulator test (tests/t*.lua) in a fake WoW environment.
set -e
python3 ci/check.py
LUA=${LUA:-lua5.4}
for t in tests/t[0-9]*.lua; do
  if ! $LUA "$t" > /tmp/aurelia-test.out 2>&1; then
    echo "FAILED: $t"; tail -25 /tmp/aurelia-test.out; exit 1
  fi
  echo "ok $t"
done
echo "all tests passed"
