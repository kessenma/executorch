# Mac Catalyst Support for ExecuTorch - Status

**Last updated:** 2026-03-05, build succeeded, ready for next steps.

## Goal

Add Mac Catalyst as a build target for ExecuTorch, alongside the existing iOS, iOS Simulator, and macOS targets. This enables running ExecuTorch in iPad apps on Mac (Catalyst).

## Current Status: BUILD SUCCEEDED

The Catalyst build compiles all targets successfully and produces correct **platform 6 (macCatalyst)** binaries with minos 17.0. Nothing is committed yet.

### Build command (already verified working):
```bash
cmake -S . -B cmake-out/catalyst --preset mac-catalyst -DCMAKE_BUILD_TYPE=Release
cmake --build cmake-out/catalyst --config Release
```

### Verify platform:
```bash
otool -l cmake-out/catalyst/Release/libexecutorch.a | grep "platform "
# Should show: platform 6
```

## Files Changed (4 files, nothing committed)

### Modified (tracked):
1. **`CMakePresets.json`** (+18 lines) — Added `mac-catalyst` preset using `MAC_CATALYST_ARM64` platform, `CMAKE_MACOSX_BUNDLE=OFF`, deployment target 17.0
2. **`tools/cmake/Utils.cmake`** (+10/-2 lines) — Modified `find_package_torch_headers()` to prepend ExecuTorch's c10 path when `EXECUTORCH_PREPEND_C10_INCLUDE` is set
3. **`scripts/build_apple_frameworks.sh`** (+2/-2 lines) — Added `mac-catalyst`/`catalyst` to PRESETS arrays

### New (untracked):
4. **`tools/cmake/preset/mac-catalyst.cmake`** — Includes `apple_common.cmake`, sets `EXECUTORCH_PREPEND_C10_INCLUDE=ON`, adds `-target arm64-apple-ios${DEPLOYMENT_TARGET}-macabi` via `add_compile_options`/`add_link_options`

## Problems Solved (chronological)

### 1. sentencepiece BUNDLE DESTINATION error
- Xcode generator + ios-cmake defaults `CMAKE_MACOSX_BUNDLE=YES`; sentencepiece doesn't handle this
- **Fix:** `CMAKE_MACOSX_BUNDLE=OFF` in CMakePresets.json

### 2. `mul_overflows` type mismatch in `c10/util/safe_numerics.h`
- On macOS `size_t` is `unsigned long` but `uint64_t` is `unsigned long long` — same width, different types. PyTorch's `safe_numerics.h` only has overloads for `uint64_t`/`int64_t`. When torch headers come first in include path, the wrong `safe_numerics.h` is found.
- Affected targets: `optimized_portable_kernels`, `optimized_kernels`, `cpublas`, `custom_ops`
- **Fix:** `EXECUTORCH_PREPEND_C10_INCLUDE` flag in `find_package_torch_headers()` prepends ExecuTorch's c10 path
- **Note:** Only happens when host has torch pip-installed. CI machines without torch won't hit this.

### 3. Libraries compiled as macOS (platform 1) instead of Catalyst (platform 6)
- ios-cmake sets `SUPPORTS_MACCATALYST=YES` but Xcode defaults to native macOS without explicit destination
- **Fix:** `add_compile_options(-target arm64-apple-ios${DEPLOYMENT_TARGET}-macabi)` in mac-catalyst.cmake

### Approaches That Did NOT Work
- **Function override in preset** — preset loads before Utils.cmake which overwrites the function
- **Macro override with PARENT_SCOPE** — pushes variable one scope too far (macros expand inline)
- **`CMAKE_XCODE_ATTRIBUTE_OTHER_CFLAGS`** — propagates to ExternalProject host tool builds (flatcc), breaking them
- **`-DTORCH_INCLUDE_DIRS=""`** — `find_package_torch_headers()` overwrites it
- **`-DPYTHON_EXECUTABLE=/usr/bin/false`** — Python needed by codegen
- **Moving torch package aside** — `find_package_torch_headers()` requires importable torch

## Full Diff

Run `git diff HEAD` and `cat tools/cmake/preset/mac-catalyst.cmake` to see all changes. Or see the snapshot captured in the conversation.

## Next Steps

1. **Test `build_apple_frameworks.sh`** — this builds all platforms (iOS, simulator, macOS, Catalyst) and creates frameworks. The script may need adjustments for how it combines the Catalyst slice into XCFrameworks.

2. **XCFramework integration** — verify the framework script correctly creates an XCFramework with the Catalyst slice. Catalyst and macOS are separate platforms in XCFrameworks, so `xcodebuild -create-xcframework` should accept both.

3. **Test in an actual Catalyst app** — link the built libraries into an iPad app running on Mac to verify everything works end-to-end.

4. **Consider `EXECUTORCH_PREPEND_C10_INCLUDE` for all Apple presets** — the c10 header conflict could theoretically affect iOS/macOS builds on machines with torch installed too. The iOS build also fails (different error: flatbuffers schema generation), so it was never tested far enough to confirm.

5. **Commit and PR** — once validated, commit all 4 files and open a PR.

## Environment

- macOS Darwin 25.3.0, Apple Silicon (arm64)
- Xcode with system Python 3.9, torch pip-installed at `/Users/ke/Library/Python/3.9/lib/python/site-packages/torch`
- ios-cmake toolchain at `third-party/ios-cmake/ios.toolchain.cmake`

## Key Files Reference

- `CMakeLists.txt:90` — loads preset via `load_build_preset()`
- `CMakeLists.txt:92` — loads `Utils.cmake` (defines `find_package_torch_headers`)
- `CMakeLists.txt:541` — calls `find_package_torch_headers()` when building optimized kernels
- `tools/cmake/preset/apple_common.cmake` — shared Apple options (XNNPACK, CoreML, MPS, etc.)
- `third-party/ios-cmake/ios.toolchain.cmake:557-573` — MAC_CATALYST Xcode attribute setup
- `third-party/CMakeLists.txt:82-101` — flatcc ExternalProject (host tool, must NOT get Catalyst flags)
- `runtime/core/portable_type/c10/c10/util/safe_numerics.h` — ExecuTorch's templated version
