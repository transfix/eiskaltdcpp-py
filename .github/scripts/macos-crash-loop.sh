#!/usr/bin/env bash
# Debug only: loop the test suite to catch intermittent native crashes.
# usage: macos-crash-loop.sh <project> <plain-runs> <gmalloc-runs> <scribble-runs>
set -u
PROJECT="$1"; FULL="${2:-10}"; GM="${3:-3}"; SCR="${4:-5}"
OUT="$PROJECT/crash-loop"; mkdir -p "$OUT"
python -c 'import sys, platform; print(sys.version, platform.platform())'
echo "=== images"
python - <<'PY'
import ctypes, ssl, sys
print("ssl:", ssl.OPENSSL_VERSION, ssl.__file__)
import _ssl; print("_ssl:", _ssl.__file__)
import eiskaltdcpp.dc_core as d; print("dc_core:", d.__file__)
libc = ctypes.CDLL(None)
libc._dyld_get_image_name.restype = ctypes.c_char_p
for i in range(libc._dyld_image_count()):
    n = libc._dyld_get_image_name(i).decode()
    if any(k in n for k in ("ssl", "crypto", "eiskalt", "stdc++", "gcc_s", "dc_core")):
        print("  ", n)
PY
SP=$(python -c 'import eiskaltdcpp, os; print(os.path.dirname(eiskaltdcpp.__file__))')
SSLSO=$(python -c 'import _ssl; print(_ssl.__file__)')
for f in "$SSLSO" "$SP"/_dc_core*.so "$SP"/.dylibs/*.dylib; do echo "--- $f"; otool -D "$f" | tail -n +2; otool -L "$f" | tail -n +2; done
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
    echo "----- tail of $label -----"; tail -60 "$log"; echo "-----"
  fi
}
ALL=("$PROJECT/tests/" --ignore="$PROJECT/tests/test_integration.py")
for i in $(seq 1 "$GM"); do
  DYLD_INSERT_LIBRARIES=/usr/lib/libgmalloc.dylib MALLOC_PROTECT_BEFORE=1 \
    run "gmalloc-$i" --capture=sys "${ALL[@]}"
done
for i in $(seq 1 "$SCR"); do
  MallocScribble=1 MallocGuardEdges=1 run "scribble-$i" --capture=sys "${ALL[@]}"
done
for i in $(seq 1 "$FULL"); do
  run "plain-$i" "${ALL[@]}"
done
echo "crash-loop: $fails of $total runs failed"
[ $fails -eq 0 ]
