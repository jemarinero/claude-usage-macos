#!/bin/bash
# Compila y empaqueta "Claude Usage.app" y un zip listo para repartir.
#
# Uso:
#   ./scripts/build.sh
#
# Variables opcionales:
#   VERSION=1.0.0                  Version que se muestra en la app.
#   DEVELOPER_ID="Developer ID Application: Nombre (TEAMID)"
#                                  Firma con tu certificado de desarrollador en vez de ad-hoc.
#   NOTARY_PROFILE=perfil          Notariza con "xcrun notarytool" (perfil creado con
#                                  "xcrun notarytool store-credentials"). Requiere DEVELOPER_ID.
set -euo pipefail

cd "$(dirname "$0")/.."
ROOT="$(pwd)"
APP_NAME="Claude Usage"
BIN_NAME="ClaudeUsage"
OUT="$ROOT/build"
APP="$OUT/$APP_NAME.app"
ZIP="$OUT/ClaudeUsage.zip"
VERSION="${VERSION:-1.0.0}"

echo "==> Compilando"
ARCH_FLAGS=(--arch arm64 --arch x86_64)
if ! swift build -c release "${ARCH_FLAGS[@]}" 2>/dev/null; then
    # El binario universal necesita Xcode completo; con solo las Command Line Tools
    # se compila para la arquitectura de este Mac.
    echo "    (sin Xcode completo: se compila solo para $(uname -m))"
    ARCH_FLAGS=()
    swift build -c release
fi
BIN_DIR="$(swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --show-bin-path)"

echo "==> Montando $APP_NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/$BIN_NAME" "$APP/Contents/MacOS/$BIN_NAME"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/claude.pdf" "$APP/Contents/Resources/claude.pdf"
iconutil -c icns "$ROOT/Resources/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

PLIST="$APP/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$PLIST"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $(date +%Y%m%d%H%M)" "$PLIST"

echo "==> Firmando"
if [ -n "${DEVELOPER_ID:-}" ]; then
    codesign --force --options runtime --timestamp --sign "$DEVELOPER_ID" "$APP"
else
    # Firma ad-hoc: suficiente para usarla en tu Mac. En otros Macs, macOS pedira
    # confirmacion la primera vez (ver README).
    codesign --force --sign - "$APP"
fi
codesign --verify --strict "$APP"

echo "==> Creando zip"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"

if [ -n "${NOTARY_PROFILE:-}" ]; then
    if [ -z "${DEVELOPER_ID:-}" ]; then
        echo "NOTARY_PROFILE requiere DEVELOPER_ID" >&2
        exit 1
    fi
    echo "==> Notarizando (puede tardar unos minutos)"
    xcrun notarytool submit "$ZIP" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$APP"
    rm -f "$ZIP"
    ditto -c -k --keepParent "$APP" "$ZIP"
fi

echo
echo "Listo:"
echo "  App: $APP"
echo "  Zip para repartir: $ZIP"
