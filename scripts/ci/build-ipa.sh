#!/usr/bin/env bash
set -euo pipefail

STEP="${1:-}"
ROOT="${CM_BUILD_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
STATE="${ROOT}/.ci-state"
PROJECT="ExternalDesk.xcodeproj"
SCHEME="ExternalDesk"
APP_NAME="SpanPane"
BUNDLE_ID="com.spanpane.app"
BUILD_ROOT="${ROOT}/build"
RAW_IPA_OUTPUT="${BUILD_IPA_OUTPUT:-build/ipa/SpanPane-1.0.2.ipa}"
if [[ "${RAW_IPA_OUTPUT}" = /* ]]; then
  IPA_OUTPUT="${RAW_IPA_OUTPUT}"
else
  IPA_OUTPUT="${ROOT}/${RAW_IPA_OUTPUT}"
fi

set_stage() {
  mkdir -p "${STATE}"
  printf '%s\n' "$1" > "${STATE}/failed-stage"
}

read_base_versions() {
  local yml="${ROOT}/project.yml"
  BASE_VERSION=$(sed -nE 's/^[[:space:]]*MARKETING_VERSION:[[:space:]]*"?([0-9]+\.[0-9]+\.[0-9]+)"?.*/\1/p' "${yml}" | head -n1)
  BASE_BUILD=$(sed -nE 's/^[[:space:]]*CURRENT_PROJECT_VERSION:[[:space:]]*"?([0-9]+)"?.*/\1/p' "${yml}" | head -n1)
  BASE_VERSION="${BASE_VERSION:-1.0.0}"
  BASE_BUILD="${BASE_BUILD:-1}"
}

case "${STEP}" in
  prep)
    rm -rf "${STATE}" "${BUILD_ROOT}"
    mkdir -p "${STATE}" "$(dirname "${IPA_OUTPUT}")"
    set_stage "Preparacion de entorno CI y XcodeGen"
    if ! command -v xcodegen >/dev/null 2>&1; then
      HOMEBREW_NO_AUTO_UPDATE=1 brew install xcodegen 2>&1 | tee -a "${STATE}/build.log"
    fi
    rm -f "${STATE}/failed-stage"
    ;;

  xcodegen)
    set_stage "Generacion del proyecto Xcode (XcodeGen)"
    cd "${ROOT}"
    xcodegen generate 2>&1 | tee -a "${STATE}/build.log"
    rm -f "${STATE}/failed-stage"
    ;;

  test)
    set_stage "Tests unitarios y UI (ExternalDeskTests)"
    cd "${ROOT}"
    sim_dest=$(xcrun simctl list devices available | grep "(Booted)" | grep -m1 "iPhone" | sed -E 's/.*\(([A-F0-9-]+)\).*/platform=iOS Simulator,id=\1/' || true)
    if [ -z "${sim_dest}" ]; then
      sim_dest=$(xcrun simctl list devices available | grep -m1 "iPhone" | sed -E 's/.*\(([A-F0-9-]+)\).*/platform=iOS Simulator,id=\1/' || true)
    fi
    if [ -z "${sim_dest}" ]; then
      sim_dest="platform=iOS Simulator,name=iPhone 18 Pro"
    fi
    echo "Ejecutando tests en: ${sim_dest}" | tee -a "${STATE}/build.log"
    xcodebuild test \
      -project "${PROJECT}" \
      -scheme "${SCHEME}" \
      -destination "${sim_dest}" \
      CODE_SIGNING_ALLOWED=NO \
      CODE_SIGNING_REQUIRED=NO \
      2>&1 | tee -a "${STATE}/build.log"
    rm -f "${STATE}/failed-stage"
    ;;

  package)
    set_stage "Compilacion Release e IPA sin firma"
    read_base_versions
    release_version="${SPANPANE_VERSION:-${BASE_VERSION}}"
    release_build="${PROJECT_BUILD_NUMBER:-${BASE_BUILD}}"
    printf '%s\n' "${release_version}" > "${STATE}/version"

    cd "${ROOT}"
    xcodebuild build \
      -project "${PROJECT}" \
      -scheme "${SCHEME}" \
      -configuration Release \
      -destination "generic/platform=iOS" \
      -derivedDataPath "${BUILD_ROOT}/derived" \
      -jobs "$(sysctl -n hw.ncpu)" \
      CODE_SIGNING_ALLOWED=NO \
      CODE_SIGNING_REQUIRED=NO \
      CODE_SIGN_IDENTITY="" \
      ARCHS=arm64 \
      ONLY_ACTIVE_ARCH=NO \
      MARKETING_VERSION="${release_version}" \
      CURRENT_PROJECT_VERSION="${release_build}" \
      2>&1 | tee -a "${STATE}/build.log"

    app="${BUILD_ROOT}/derived/Build/Products/Release-iphoneos/${APP_NAME}.app"
    test -d "${app}"

    staging="${BUILD_ROOT}/staging"
    rm -rf "${staging}"
    mkdir -p "${staging}/Payload"
    cp -R "${app}" "${staging}/Payload/${APP_NAME}.app"

    # SideStore anade sufijo de Team ID al instalar; Watch/ provocaria errores de identificador.
    rm -rf "${staging}/Payload/${APP_NAME}.app/Watch"

    bundle_id=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "${staging}/Payload/${APP_NAME}.app/Info.plist")
    actual_ver=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "${staging}/Payload/${APP_NAME}.app/Info.plist")
    actual_build=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "${staging}/Payload/${APP_NAME}.app/Info.plist")
    echo "Verificado IPA bundle=${bundle_id} version=${actual_ver} build=${actual_build}" | tee -a "${STATE}/build.log"

    test "${bundle_id}" = "${BUNDLE_ID}"
    test "${actual_ver}" = "${release_version}"
    test "${actual_build}" = "${release_build}"
    test -f "${staging}/Payload/${APP_NAME}.app/Assets.car"
    test -f "${staging}/Payload/${APP_NAME}.app/PrivacyInfo.xcprivacy"

    mkdir -p "$(dirname "${IPA_OUTPUT}")"
    cd "${staging}"
    zip -qr -y "${IPA_OUTPUT}" Payload
    unzip -tq "${IPA_OUTPUT}" >/dev/null
    rm -rf "${staging}"
    rm -f "${STATE}/failed-stage"
    touch "${STATE}/success"
    echo "IPA generado correctamente: ${IPA_OUTPUT}" | tee -a "${STATE}/build.log"
    ;;

  *)
    echo "Uso: $0 {prep|xcodegen|test|package}" >&2
    exit 1
    ;;
esac
