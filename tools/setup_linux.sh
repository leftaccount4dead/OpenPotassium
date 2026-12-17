#!/usr/bin/env bash
# set up and build every component this host can actually build.
# Windows-only targets (injector, driver, executor, tauri) are reported, not attempted.
set -u

Root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$Root" || exit 1

PASS=0
FAIL=0
step() { printf '\n=== %s ===\n' "$1"; }
ok()   { printf 'PASS  %s\n' "$1"; PASS=$((PASS + 1)); }
bad()  { printf 'FAIL  %s\n' "$1"; FAIL=$((FAIL + 1)); }

have() { command -v "$1" >/dev/null 2>&1; }

# --- host toolchain report ------------------------------------------------
step "toolchain"
for t in node npm python3 cargo rustc cmake gcc; do
    if have "$t"; then
        printf '  %-8s %s\n' "$t" "$("$t" --version 2>&1 | head -1)"
    else
        printf '  %-8s MISSING\n' "$t"
    fi
done

# --- B1 frontend ----------------------------------------------------------
step "B1 frontend (npm ci + vite build)"
if have node && have npm; then
    if npm --prefix src/frontend ci && npm --prefix src/frontend run build; then
        [ -f src/frontend/dist/index.html ] && ok "frontend -> src/frontend/dist/" || bad "frontend build produced no dist/index.html"
    else
        bad "frontend build"
    fi
else
    bad "frontend (node/npm missing)"
fi

# --- B2 decompiler Rust workspace ----------------------------------------
step "B2 decompiler Rust crates (cargo build --release)"
if have cargo; then
    if (cd src/decompiler && cargo build --release --workspace); then
        ok "decompiler crates release build on host (src/decompiler/target/release/)"
    else
        bad "decompiler crates release build"
    fi
else
    bad "decompiler crates (cargo missing)"
fi

# --- components that need Windows ----------------------------------------
step "Windows-only targets (not buildable on this host)"
printf '  tauri       -> needs Windows + MSVC + WebView2 (webview2-com / windows crates)\n'
printf '  decompiler  -> needs MSVC + CMake + cargo (cpp/main.cpp links ws2_32 etc.)\n'
printf '  injector    -> needs MSVC + CMake; optional -DPOTASSIUM_IQVW64E_PATH=<iqvw64e.sys>\n'
printf '  driver      -> needs MSVC + WDK 10.0.26100 (-DPOTASSIUM_WDK_NUGET_DIR=<dir>)\n'
printf '  executor    -> needs MSVC + CMake (MASM/Crypto++ + DX11)\n'
printf '  build them on Windows: powershell -File tools\\build_all.ps1\n'

printf '\n=== summary ===\nPASS %d  FAIL %d\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
