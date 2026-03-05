# Copyright (c) Meta Platforms, Inc. and affiliates.
# All rights reserved.
#
# This source code is licensed under the BSD-style license found in the
# LICENSE file in the root directory of this source tree.

include(${PROJECT_SOURCE_DIR}/tools/cmake/preset/apple_common.cmake)

# When cross-compiling for Catalyst, the host's PyTorch c10 headers can
# conflict with ExecuTorch's own c10 (e.g. different mul_overflows overloads
# for size_t vs uint64_t). This flag tells find_package_torch_headers() to
# prepend ExecuTorch's c10 path so it always wins.
set(EXECUTORCH_PREPEND_C10_INCLUDE ON CACHE BOOL "" FORCE)

# Ensure the Catalyst target triple is passed to the compiler. The ios-cmake
# toolchain sets CMAKE_C_COMPILER_TARGET but the Xcode generator doesn't always
# honor it. add_compile_options here affects all targets in this project but not
# ExternalProject builds (flatcc, flatbuffers) which have their own cmake config.
add_compile_options(-target arm64-apple-ios${DEPLOYMENT_TARGET}-macabi)
add_link_options(-target arm64-apple-ios${DEPLOYMENT_TARGET}-macabi)
