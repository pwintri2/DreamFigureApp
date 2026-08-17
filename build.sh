#!/usr/bin/env bash

set -euo pipefail

APP_NAME="DreamFigureApp"
BUNDLE_ID="com.pwintri.dreamfigure"
MINIMUM_MACOS_VERSION="13.0"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SOURCE_DIR="${ROOT_DIR}/DreamFigureApp"
TEST_DIR="${ROOT_DIR}/Tests"
BUILD_DIR="${ROOT_DIR}/Build"
APP_BUNDLE="${BUILD_DIR}/${APP_NAME}.app"
CONTENTS_DIR="${APP_BUNDLE}/Contents"
EXECUTABLE_PATH="${CONTENTS_DIR}/MacOS/${APP_NAME}"

RUN_AFTER_BUILD=false
RUN_TESTS=false

usage() {
    cat <<'EOF'
Gebruik: ./build.sh [--test] [--run]

  --test  Compileer en voer de modeltests uit vóór de app-build.
  --run   Open de app nadat bouwen en ondertekenen zijn geslaagd.
  --help  Toon deze hulptekst.

De opties kunnen worden gecombineerd, bijvoorbeeld: ./build.sh --test --run
EOF
}

for argument in "$@"; do
    case "${argument}" in
        --test)
            RUN_TESTS=true
            ;;
        --run)
            RUN_AFTER_BUILD=true
            ;;
        --help|-h)
            usage
            exit 0
            ;;
        *)
            echo "Onbekende optie: ${argument}" >&2
            usage >&2
            exit 64
            ;;
    esac
done

SOURCE_FILES=(
    "${SOURCE_DIR}/DreamFigureApp.swift"
    "${SOURCE_DIR}/ContentView.swift"
    "${SOURCE_DIR}/Models.swift"
    "${SOURCE_DIR}/ChatManager.swift"
    "${SOURCE_DIR}/APIService.swift"
)

for source_file in "${SOURCE_FILES[@]}"; do
    if [[ ! -f "${source_file}" ]]; then
        echo "Ontbrekend bronbestand: ${source_file}" >&2
        exit 66
    fi
done

if ! command -v xcrun >/dev/null 2>&1; then
    echo "xcrun ontbreekt. Installeer eerst de Xcode Command Line Tools." >&2
    exit 69
fi

SWIFTC="$(xcrun --sdk macosx --find swiftc)"
SDK_PATH="$(xcrun --sdk macosx --show-sdk-path)"
NATIVE_ARCH="$(uname -m)"

case "${NATIVE_ARCH}" in
    arm64|x86_64) ;;
    *)
        echo "Niet-ondersteunde Mac-architectuur: ${NATIVE_ARCH}" >&2
        exit 69
        ;;
esac

STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/dreamfigure-build.XXXXXX")"
cleanup() {
    rm -rf "${STAGING_DIR}"
}
trap cleanup EXIT

run_tests() {
    local test_source="${TEST_DIR}/DreamFigureAppTests.swift"
    local test_binary="${STAGING_DIR}/DreamFigureAppTests"

    if [[ ! -f "${test_source}" ]]; then
        echo "Ontbrekend testbestand: ${test_source}" >&2
        exit 66
    fi

    echo "→ Modeltests compileren (${NATIVE_ARCH})"
    "${SWIFTC}" \
        -parse-as-library \
        -target "${NATIVE_ARCH}-apple-macosx${MINIMUM_MACOS_VERSION}" \
        -sdk "${SDK_PATH}" \
        -framework SwiftUI \
        -framework AppKit \
        -framework Security \
        "${SOURCE_DIR}/Models.swift" \
        "${SOURCE_DIR}/APIService.swift" \
        "${SOURCE_DIR}/ChatManager.swift" \
        "${test_source}" \
        -o "${test_binary}"

    echo "→ Modeltests uitvoeren"
    "${test_binary}"
}

if [[ "${RUN_TESTS}" == true ]]; then
    run_tests
fi

compile_architecture() {
    local architecture="$1"
    local output_path="${STAGING_DIR}/${APP_NAME}-${architecture}"
    local log_path="${STAGING_DIR}/swiftc-${architecture}.log"

    if "${SWIFTC}" \
        -parse-as-library \
        -O \
        -whole-module-optimization \
        -target "${architecture}-apple-macosx${MINIMUM_MACOS_VERSION}" \
        -sdk "${SDK_PATH}" \
        -module-name "${APP_NAME}" \
        -framework SwiftUI \
        -framework AppKit \
        -framework Security \
        "${SOURCE_FILES[@]}" \
        -o "${output_path}" >"${log_path}" 2>&1; then
        echo "✓ ${architecture} gecompileerd"
        return 0
    fi

    echo "⚠ Compilatie voor ${architecture} is niet beschikbaar:" >&2
    sed 's/^/  /' "${log_path}" >&2
    return 1
}

echo "→ Schone build voorbereiden"
if [[ "${BUILD_DIR}" != "${ROOT_DIR}/Build" ]]; then
    echo "Interne fout: onverwacht buildpad." >&2
    exit 70
fi
rm -rf "${BUILD_DIR}"
mkdir -p "${CONTENTS_DIR}/MacOS" "${CONTENTS_DIR}/Resources" "${CONTENTS_DIR}/Frameworks"

COMPILED_ARCHITECTURES=()
for architecture in arm64 x86_64; do
    if compile_architecture "${architecture}"; then
        COMPILED_ARCHITECTURES+=("${architecture}")
    fi
done

if [[ "${#COMPILED_ARCHITECTURES[@]}" -eq 0 ]]; then
    echo "De app kon voor geen enkele Mac-architectuur worden gecompileerd." >&2
    exit 1
elif [[ "${#COMPILED_ARCHITECTURES[@]}" -eq 2 ]]; then
    echo "→ Universeel uitvoerbaar bestand samenstellen"
    xcrun lipo -create \
        "${STAGING_DIR}/${APP_NAME}-arm64" \
        "${STAGING_DIR}/${APP_NAME}-x86_64" \
        -output "${EXECUTABLE_PATH}"
else
    architecture="${COMPILED_ARCHITECTURES[0]}"
    echo "→ Enkelvoudige ${architecture}-build gebruiken"
    cp "${STAGING_DIR}/${APP_NAME}-${architecture}" "${EXECUTABLE_PATH}"
fi
chmod 755 "${EXECUTABLE_PATH}"

cat >"${CONTENTS_DIR}/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "https://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>nl</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.lifestyle</string>
    <key>LSMinimumSystemVersion</key>
    <string>${MINIMUM_MACOS_VERSION}</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

plutil -lint "${CONTENTS_DIR}/Info.plist" >/dev/null

echo "→ App ad-hoc ondertekenen"
codesign --force --deep --sign - --timestamp=none "${APP_BUNDLE}"
codesign --verify --deep --strict "${APP_BUNDLE}"

echo "✓ Gebouwd: ${APP_BUNDLE}"
echo "  Architecturen: $(xcrun lipo -archs "${EXECUTABLE_PATH}")"

if [[ "${RUN_AFTER_BUILD}" == true ]]; then
    echo "→ ${APP_NAME} openen"
    open "${APP_BUNDLE}"
fi
