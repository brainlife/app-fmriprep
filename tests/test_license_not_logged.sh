#!/bin/bash
# Checks that the FreeSurfer license block in `main` never prints the license to the
# log (main runs with `set -x`), and that license.txt is still written the same way.
# Run from the repository root: bash tests/test_license_not_logged.sh
set -e

repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

# the license block of main, from its comment to the next section
awk '/^# set FreeSurfer/,/^#clean up previous workdir/' "$repo/main" > "$work/block.sh"
grep -q 'license.txt' "$work/block.sh" || { echo "FAIL: license block not found in main"; exit 1; }

fail=0
license='fake@example.org 12345 *SECRETLINE3 SECRETKEY4'
export FREESURFER_LICENSE="$license"

# 1. license set: nothing secret in the trace, license.txt as before
(cd "$work" && bash -c "set -x; set -e; source ./block.sh; echo after-block" > stdout.txt 2> stderr.txt)
if grep -q 'SECRET' "$work/stderr.txt" "$work/stdout.txt"; then
    echo "FAIL: license appears in the log:"; grep 'SECRET' "$work/stderr.txt" "$work/stdout.txt"; fail=1
fi
expected=$(cd "$work" && echo $FREESURFER_LICENSE)   # how main has always written it
if [ "$(cat "$work/license.txt")" != "$expected" ]; then
    echo "FAIL: license.txt differs: '$(cat "$work/license.txt")' vs '$expected'"; fail=1
fi
grep -q '^+ echo after-block' "$work/stderr.txt" || { echo "FAIL: tracing not turned back on after the block"; fail=1; }

# 2. license missing: still stops with the message
rm -f "$work/license.txt"
unset FREESURFER_LICENSE
if (cd "$work" && bash -c "set -x; set -e; source ./block.sh; echo after-block" > stdout2.txt 2>&1); then
    echo "FAIL: block did not stop when FREESURFER_LICENSE is unset"; fail=1
fi
grep -q 'Please set FREESURFER_LICENSE' "$work/stdout2.txt" || { echo "FAIL: missing-license message not printed"; fail=1; }

[ $fail -eq 0 ] && echo "PASS: license not logged; license.txt written as before; missing license still stops the App"
exit $fail
