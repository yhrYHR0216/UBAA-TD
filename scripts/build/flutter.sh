#!/usr/bin/env bash
# 在当前原生 runner 上构建一个明确的平台目标。
set -euo pipefail

platform=${1:-host}
mode=${2:-debug}
platform=${platform#platform=}
mode=${mode#mode=}
script_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
# shellcheck source=../lib/repo.sh
source "$script_dir/../lib/repo.sh"
repo_root=$(ubaa_repo_root)
# shellcheck source=../lib/toolchain.sh
source "$script_dir/../lib/toolchain.sh" build
: "${UBAA_FLUTTER_HOME:?请设置 UBAA_FLUTTER_HOME 为锁定 Flutter SDK 的绝对路径}"
flutter_command=(python3 "$script_dir/../lib/toolchain.py" flutter)
app_root=$repo_root/apps/ubaa_flutter

app_service_defines=()
for key in UBAA_APP_SERVICE_URL UBAA_DISTRIBUTION_CHANNEL; do
  if [[ -n "${!key:-}" ]]; then
    app_service_defines+=("--dart-define=$key=${!key}")
  fi
done

flutter_build() {
  if [[ ${UBAA_FLUTTER_VERBOSE:-0} == 1 ]]; then
    "${flutter_command[@]}" build "$@" ${app_service_defines[@]+"${app_service_defines[@]}"} -v
  else
    "${flutter_command[@]}" build "$@" ${app_service_defines[@]+"${app_service_defines[@]}"}
  fi
}

"$repo_root/scripts/check/flutter-toolchains.sh" official
if [[ "$mode" != debug && "$mode" != release ]]; then
  printf 'error: 构建模式只能是 debug 或 release\n' >&2
  exit 2
fi

(
  cd "$app_root"
  "${flutter_command[@]}" pub get --enforce-lockfile
  # TD 手动打包使用原生平台检查和归档步骤，保留开发分支的默认构建方式。
  td_package=false
  if [[ ${GITHUB_EVENT_NAME:-} == workflow_dispatch && ( ${GITHUB_REF:-} == refs/heads/td-packages || ${GITHUB_REF:-} == refs/heads/td-android ) ]]; then
    td_package=true
    mode=release
    # 避免 Android 构建时全程序链接优化与 Gradle 同时占用大量内存。
    if [[ $platform == android-apk ]]; then
      export CARGO_PROFILE_RELEASE_LTO=off
      export CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
      export CARGO_PROFILE_RELEASE_OPT_LEVEL=1
      export CARGO_BUILD_JOBS=2
      export GRADLE_OPTS='-Dorg.gradle.workers.max=2 -Dorg.gradle.jvmargs=-Xmx3072m'
    fi
    echo "::notice::UBAA-TD Release 构建，原生检查流程的归档名仍含 debug"
  fi
  case "$platform" in
    host)
      case "$(uname -s)" in
        Darwin) flutter_build macos --"$mode" ;;
        Linux) flutter_build linux --"$mode" ;;
        MINGW*|MSYS*|CYGWIN*) flutter_build windows --"$mode" ;;
        *) printf 'error: 不支持的 host：%s\n' "$(uname -s)" >&2; exit 2 ;;
      esac
      ;;
    macos) flutter_build macos --"$mode" ;;
    linux) flutter_build linux --"$mode" ;;
    windows) flutter_build windows --"$mode" ;;
    android-apk)
      if [[ -n "${ANDROID_ABI:-}" && -n "${ANDROID_TARGET:-}" ]]; then
        case "$ANDROID_ABI:$ANDROID_TARGET" in
          arm64-v8a:android-arm64|armeabi-v7a:android-arm|x86_64:android-x64) ;;
          *) printf 'error: ANDROID_ABI (%s) 与 ANDROID_TARGET (%s) 不匹配\n' "$ANDROID_ABI" "$ANDROID_TARGET" >&2; exit 2 ;;
        esac
      fi
      case "${ANDROID_TARGET:-}" in
        '') flutter_build apk --"$mode" ;;
        android-arm|android-arm64|android-x64)
          flutter_build apk --"$mode" "--target-platform=$ANDROID_TARGET" ;;
        *) printf 'error: 不支持的 Android 构建架构\n' >&2; exit 2 ;;
      esac
      if [[ $td_package == true ]]; then
        # 既有跨平台任务通过固定文件名收集 APK，保留原始未签名文件供本机签名。
        local_apks=build/app/outputs/flutter-apk
        cp "$local_apks/app-release.apk" "$local_apks/app-debug.apk"
      fi
      ;;
    android-appbundle) flutter_build appbundle --"$mode" ;;
    ios-simulator)
      if [[ "$mode" == release ]]; then
        printf 'error: iOS simulator 不支持 release；请使用 debug\n' >&2
        exit 2
      fi
      # Xcode 27.2 的 lipo 无法一次校验多个架构，Flutter 的 debug_unpack_ios 会误报缺架构；
      # 此时只编本机架构，旧版 Xcode 仍构建 arm64 + x86_64。
      # 仅匹配参数解析错误；探针缺少架构或工具不可用时不改变构建目标。
      lipo_diagnostic=$(LC_ALL=C lipo /usr/bin/true -verify_arch x86_64 arm64e 2>&1) || true
      if [[ "$lipo_diagnostic" == *'-verify_arch requires exactly one input file'* ]]; then
        export FLUTTER_XCODE_ARCHS=${FLUTTER_XCODE_ARCHS:-$(uname -m)}
        printf 'note: lipo 不支持多架构校验，模拟器只构建 %s\n' "$FLUTTER_XCODE_ARCHS" >&2
      fi
      flutter_build ios --simulator --debug --no-codesign
      ;;
    ios-device) flutter_build ios --"$mode" --no-codesign ;;
    *) printf 'error: 未知平台：%s\n' "$platform" >&2; exit 2 ;;
  esac
)
