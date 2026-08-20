#!/bin/zsh

set -euo pipefail

SCRIPT_DIR="${0:A:h}"
PROJECT_DIR="${SCRIPT_DIR:h}"
APP_DIR="${PROJECT_DIR}/dist/Open File.app"
CONTENTS_DIR="${APP_DIR}/Contents"
MACOS_DIR="${CONTENTS_DIR}/MacOS"

swift build -c release --package-path "${PROJECT_DIR}"

if [[ -d "${APP_DIR}" ]]; then
    rm -rf "${APP_DIR}"
fi

mkdir -p "${MACOS_DIR}"
cp "${PROJECT_DIR}/.build/release/OpenFile" "${MACOS_DIR}/OpenFile"
cp "${PROJECT_DIR}/Resources/Info.plist" "${CONTENTS_DIR}/Info.plist"

codesign --force --deep --sign - "${APP_DIR}"

echo "Built ${APP_DIR}"
