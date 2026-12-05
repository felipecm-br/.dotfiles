# Ente Auth — native Linux desktop app.
# Upstream publishes x86_64 binaries only; on aarch64 we build the Flutter
# Linux release bundle in a temporary workspace and delete all build artifacts
# (Flutter SDK, pub cache, Cargo target, source checkout) right after install.

if command -v ente-auth &>/dev/null || command -v enteauth &>/dev/null; then
  return 0
fi

local arch="$(uname -m)"
if [[ "$arch" == "x86_64" ]]; then
  pkg_install ente-auth-bin-jetm || return 1
  return 0
fi

local tag="${ENTE_AUTH_TAG:-auth-v4.4.27}"
local flutter_tag="${ENTE_AUTH_FLUTTER_TAG:-3.47.8}"
local install_dir="$HOME/.local/share/ente-auth"
local build_dir="/tmp/ente-auth-build"
local cargo_target="/var/tmp/ente-auth-cargo-target"

_ente_auth_cleanup() {
  rm -rf "$build_dir" "$cargo_target"
}
trap _ente_auth_cleanup EXIT INT TERM

rm -rf "$build_dir" "$cargo_target"
mkdir -p "$build_dir/pub-cache" "$build_dir/xdg-cache" "$HOME/.local/bin"

git clone --depth 1 --branch "$flutter_tag" https://github.com/flutter/flutter.git "$build_dir/flutter" || return 1
git clone --depth 1 --branch "$tag" https://github.com/ente-io/ente.git "$build_dir/ente" || return 1
(
  cd "$build_dir/ente" &&
  git submodule update --init --recursive --depth 1 mobile/
) || return 1

(
  export PATH="$build_dir/flutter/bin:$HOME/.cargo/bin:$PATH"
  export PUB_CACHE="$build_dir/pub-cache"
  export XDG_CACHE_HOME="$build_dir/xdg-cache"
  export CARGO_TARGET_DIR="$cargo_target"

  flutter --disable-analytics
  flutter config --enable-linux-desktop --no-analytics

  cd "$build_dir/ente/mobile/apps/auth" || exit 1
  flutter pub get --enforce-lockfile || exit 1

  # Generate Rust/Dart FRB bindings before building the Linux target.
  (cd "$build_dir/ente/rust" && cargo codegen frb auth) || exit 1

  # Skip Android-only JNI FFI plugin on Linux (avoids JDK build dependency).
  local jni_cmake="$build_dir/ente/mobile/apps/auth/linux/flutter/ephemeral/.plugin_symlinks/jni/linux/CMakeLists.txt"
  if [[ -f "$jni_cmake" ]]; then
    cat > "$jni_cmake" <<'EOF'
cmake_minimum_required(VERSION 3.10)
project(jni_library VERSION 0.0.1 LANGUAGES C)
set(jni_bundled_libraries "" PARENT_SCOPE)
EOF
  fi

  # Clang 21+ treats whitespace before literal operator suffix as -Werror.
  local json_hpp="$build_dir/ente/mobile/apps/auth/linux/flutter/ephemeral/.plugin_symlinks/flutter_secure_storage_linux/linux/include/json.hpp"
  [[ -f "$json_hpp" ]] && sed -i 's/operator "" _json/operator ""_json/g' "$json_hpp"

  flutter build linux --release || true

  local release_dir="$build_dir/ente/mobile/apps/auth/build/linux/arm64/release"
  [[ -f "$release_dir/cmake_install.cmake" ]] || exit 1
  rm -rf "$install_dir"
  mkdir -p "$install_dir"
  sed -i "s|/usr/local|$install_dir|g" "$release_dir/cmake_install.cmake"
  cmake -P "$release_dir/cmake_install.cmake" || exit 1
) || { _ente_auth_cleanup; trap - EXIT INT TERM; return 1; }

ln -sf "$install_dir/enteauth" "$HOME/.local/bin/ente-auth"
_ente_auth_cleanup
trap - EXIT INT TERM
