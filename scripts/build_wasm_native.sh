#!/bin/bash
# build_wasm_native.sh: the same build as build_wasm.sh (docker), with a local emsdk instead of the docker image.
#   EMSDK_DIR=~/emsdk-4.0.20 scripts/build_wasm_native.sh          main + compat
#   SKIP_COMPAT=1 / SKIP_MAIN=1 / SKIP_JSPI=1                      skip one of them
# The compat build needs wasm-opt with scripts/binaryen-asyncify-try.patch (see "Asyncify with wasm exceptions" in
# README-dev.md). Put it at WASM_OPT_PATCHED; it is used for the compat build only.
set -e
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
EMSDK_DIR="${EMSDK_DIR:-$HOME/emsdk-4.0.20}"
source "$EMSDK_DIR/emsdk_env.sh" > /dev/null
JOBS="${JOBS:-$(sysctl -n hw.ncpu 2>/dev/null || nproc)}"
EMDAWNWEBGPU_DIR="$ROOT/build/emdawn/emdawnwebgpu_pkg"
[ -f "$EMDAWNWEBGPU_DIR/emdawnwebgpu.port.py" ] || { echo "missing $EMDAWNWEBGPU_DIR (see build_wasm.sh for the download)"; exit 1; }
cd "$ROOT"
if [ -z "$SKIP_MAIN" ]; then
  mkdir -p build && cd build
  emcmake cmake .. -DEMSCRIPTEN_SYSTEM_PROCESSOR=wasm -DLLAMA_WASM_MEM64=OFF -DGGML_RPC=ON -DGGML_WEBGPU=ON -DGGML_WEBGPU_JSPI=ON -DEMDAWNWEBGPU_DIR="$EMDAWNWEBGPU_DIR" -DWLLAMA_TEST_BACKEND=OFF
  emmake make wllama -j"$JOBS"
  cd "$ROOT" && mkdir -p src/wasm && node scripts/pack_wasm.js build/wllama.wasm src/wasm/wllama.wasm
fi
if [ -z "$SKIP_COMPAT" ]; then
  WASM_OPT_PATCHED="${WASM_OPT_PATCHED:-$ROOT/scripts/.binaryen-cache/wasm-opt-patched}"
  [ -x "$WASM_OPT_PATCHED" ] || { echo "missing patched wasm-opt at $WASM_OPT_PATCHED"; exit 1; }
  # emcc runs $EMSDK/upstream/bin/wasm-opt; swap in the patched one for this build, put the original back after
  ORIG="$EMSDK_DIR/upstream/bin/wasm-opt"
  [ -f "$ORIG.orig" ] || cp "$ORIG" "$ORIG.orig"
  cp "$WASM_OPT_PATCHED" "$ORIG"
  trap 'cp "$ORIG.orig" "$ORIG"' EXIT
  mkdir -p build-compat && cd build-compat
  emcmake cmake .. -DEMSCRIPTEN_SYSTEM_PROCESSOR=wasm -DWLLAMA_COMPAT=ON -DLLAMA_WASM_MEM64=OFF -DGGML_RPC=ON -DGGML_WEBGPU=ON -DGGML_WEBGPU_JSPI=OFF -DEMDAWNWEBGPU_DIR="$EMDAWNWEBGPU_DIR" -DWLLAMA_TEST_BACKEND=OFF
  emmake make wllama -j"$JOBS"
  cd "$ROOT" && mkdir -p compat/wasm && node scripts/pack_wasm.js build-compat/wllama.wasm compat/wasm/wllama.wasm
fi
if [ -z "$SKIP_JSPI" ]; then
  # JSPI, no relaxed SIMD (iOS Safari); shipped in the compat package as wasm/wllama-jspi.wasm
  mkdir -p build-jspi && cd build-jspi
  emcmake cmake .. -DEMSCRIPTEN_SYSTEM_PROCESSOR=wasm -DWLLAMA_NO_RELAXED_SIMD=ON -DLLAMA_WASM_MEM64=OFF -DGGML_RPC=ON -DGGML_WEBGPU=ON -DGGML_WEBGPU_JSPI=ON -DEMDAWNWEBGPU_DIR="$EMDAWNWEBGPU_DIR" -DWLLAMA_TEST_BACKEND=OFF
  emmake make wllama -j"$JOBS"
  cd "$ROOT" && node scripts/pack_wasm.js build-jspi/wllama.wasm compat/wasm/wllama-jspi.wasm
fi
ls -lh src/wasm/wllama.wasm compat/wasm/wllama.wasm compat/wasm/wllama-jspi.wasm 2>/dev/null
