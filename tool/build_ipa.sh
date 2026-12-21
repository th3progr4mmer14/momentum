#!/usr/bin/env bash
# Genera build/ipa/Momentum.ipa SIN firmar, para instalarlo con SideStore
# (SideStore lo firma con tu Apple ID gratis y lo refresca cada 7 días).
#
# Uso: ./tool/build_ipa.sh
set -euo pipefail

# Siempre desde la raíz del proyecto, se llame desde donde se llame.
cd "$(dirname "$0")/.."

IPA_DIR="build/ipa"
IPA_PATH="$IPA_DIR/Momentum.ipa"
EXPECTED_APP="build/ios/iphoneos/Runner.app"

echo "==> flutter clean"
flutter clean

echo "==> flutter pub get"
flutter pub get

echo "==> flutter build ios --release --no-codesign"
flutter build ios --release --no-codesign

APP_PATH="$EXPECTED_APP"
if [[ ! -d "$APP_PATH" ]]; then
  echo "!! No encontré $EXPECTED_APP. Buscando Runner.app dentro de build/..." >&2
  FOUND="$(find build -type d -name 'Runner.app' -path '*iphoneos*' 2>/dev/null | head -n 1)"
  if [[ -z "$FOUND" ]]; then
    FOUND="$(find build -type d -name 'Runner.app' 2>/dev/null | head -n 1)"
  fi
  if [[ -z "$FOUND" ]]; then
    echo "!! No hay ningún Runner.app dentro de build/. Revisa la salida de flutter build." >&2
    exit 1
  fi
  echo "!! Runner.app está en: $FOUND (se usará esa ruta)" >&2
  APP_PATH="$FOUND"
fi

echo "==> Empaquetando $APP_PATH"
rm -rf "$IPA_DIR"
mkdir -p "$IPA_DIR/Payload"
# ditto conserva symlinks y permisos de los frameworks (cp -R a veces no).
ditto "$APP_PATH" "$IPA_DIR/Payload/Runner.app"

# Un .ipa es un zip con Payload/ en la raíz.
(cd "$IPA_DIR" && zip -qry -X Momentum.ipa Payload)
rm -rf "$IPA_DIR/Payload"

SIZE="$(du -h "$IPA_PATH" | cut -f1)"
echo
echo "Listo: $(pwd)/$IPA_PATH ($SIZE)"
