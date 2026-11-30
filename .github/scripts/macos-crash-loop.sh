#!/usr/bin/env bash
# Debug only: loop the test suite to catch intermittent native crashes.
# usage: macos-crash-loop.sh <project> <full-runs> <native-runs>
set -u
PROJECT="$1"; FULL="${2:-10}"; NATIVE="${3:-40}"
OUT="$PROJECT/crash-loop"; mkdir -p "$OUT"
python -c 'import sys, platform; print(sys.version, platform.platform())'
fails=0; total=0
run() {  # run <label> <pytest args...>
  local label="$1"; shift
  total=$((total+1))
  local log="$OUT/$label.log"
  python -X faulthandler -m pytest -p no:cacheprovider -q "$@" >"$log" 2>&1
  local rc=$?
  echo "$label rc=$rc $(tail -1 "$log")"
  if [ $rc -ne 0 ]; then
    fails=$((fails+1))
    echo "----- tail of $label -----"; tail -120 "$log"; echo "-----"
  fi
}
for i in $(seq 1 "$FULL"); do
  run "full-$i" "$PROJECT/tests/" --ignore="$PROJECT/tests/test_integration.py"
done
for i in $(seq 1 "$NATIVE"); do
  run "native-$i" --capture=sys "$PROJECT/tests/test_dc_core.py" \
    "$PROJECT/tests/test_lua_integration.py" "$PROJECT/tests/test_swig_managers.py" \
    "$PROJECT/tests/test_swig_listeners.py"
done
echo "crash-loop: $fails of $total runs failed"
mkdir -p "$OUT/reports"
cp "$HOME"/Library/Logs/DiagnosticReports/*ython* "$OUT/reports/" 2>/dev/null || true
ls -la "$OUT/reports"
[ $fails -eq 0 ]
