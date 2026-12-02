#!/usr/bin/env bash

set -euo pipefail

TENANT_ID="${1:-}"
APP_ID="${2:-}"

usage() {
  echo "Usage: $0 <tenantId> <appId> [outputDir]"
  echo "       $0 hq afyakit"
}

if [[ -z "$TENANT_ID" || -z "$APP_ID" ]]; then
  usage
  exit 2
fi

validate_id() {
  local value="$1"
  local label="$2"

  if [[ ! "$value" =~ ^[a-z][a-z0-9_-]*$ ]]; then
    echo "❌ Invalid $label: $value" >&2
    exit 2
  fi
}

validate_id "$TENANT_ID" "tenant ID"
validate_id "$APP_ID" "app ID"

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

WEB_DIR="$ROOT_DIR/web"
BUILD_DIR="${3:-$ROOT_DIR/build/web}"

# HQ has an explicit bootstrap and branding identity.
if [[ "$TENANT_ID:$APP_ID" == "afyakit:afyakit" || "$TENANT_ID:$APP_ID" == "rpmoc:rpmoc" ]]; then
  BRANDING_DIR="$WEB_DIR/tenants/afyakit"
elif [[ "$TENANT_ID" == "hq" ]]; then
  if [[ "$APP_ID" != "afyakit" ]]; then
    echo "❌ HQ branding requires app ID: afyakit" >&2
    exit 2
  fi

  BRANDING_DIR="$WEB_DIR/tenants/afyakit"
else
  BRANDING_DIR="$WEB_DIR/tenants/$TENANT_ID/apps/$APP_ID"
fi

if [[ ! -d "$BRANDING_DIR" ]]; then
  echo "❌ Web branding directory not found:"
  echo "   $BRANDING_DIR"
  exit 2
fi

if [[ ! -d "$BUILD_DIR" ]]; then
  echo "❌ Flutter Web build not found:"
  echo "   $BUILD_DIR"
  echo "   Build the selected application first."
  exit 2
fi

# AfyaKit HQ currently uses manifest.json.
# Both manifest filenames are accepted as source files.
if [[ -f "$BRANDING_DIR/manifest.webmanifest" ]]; then
  APP_MANIFEST="$BRANDING_DIR/manifest.webmanifest"
elif [[ -f "$BRANDING_DIR/manifest.json" ]]; then
  APP_MANIFEST="$BRANDING_DIR/manifest.json"
else
  echo "❌ Missing Web manifest:"
  echo "   $BRANDING_DIR/manifest.webmanifest"
  echo "   or"
  echo "   $BRANDING_DIR/manifest.json"
  exit 2
fi

APP_FAVICON="$BRANDING_DIR/favicon.png"
APP_ICONS="$BRANDING_DIR/icons"

# Explicit AfyaKit branding consumers reuse its existing shared favicon.
if [[ ( "$TENANT_ID" == "hq" || "$TENANT_ID:$APP_ID" == "afyakit:afyakit" || "$TENANT_ID:$APP_ID" == "rpmoc:rpmoc" ) && ! -f "$APP_FAVICON" ]]; then
  APP_FAVICON="$WEB_DIR/favicon.png"
fi

require_file() {
  local path="$1"

  if [[ ! -f "$path" ]]; then
    echo "❌ Missing Web branding file: $path"
    exit 2
  fi
}

# Validate everything before modifying build/web.
require_file "$APP_MANIFEST"
require_file "$APP_FAVICON"
node - "$APP_MANIFEST" "$BRANDING_DIR" <<'NODE'
const fs = require('fs');
const path = require('path');
const manifest = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
if (!Array.isArray(manifest.icons)) throw new Error('Missing manifest icon list');
for (const icon of manifest.icons) {
  const local = typeof icon.src === 'string' ? icon.src.split('?')[0] : '';
  if (!/^icons\/[A-Za-z0-9_.-]+$/.test(local) || !fs.statSync(path.join(process.argv[3], local)).isFile()) {
    throw new Error('Missing or unsupported manifest icon');
  }
}
NODE

echo "🎨 Applying Web branding"
echo "   Tenant: $TENANT_ID"
echo "   App:    $APP_ID"
echo "   Source: $BRANDING_DIR"
echo "   Target: $BUILD_DIR"

cp "$APP_MANIFEST" \
  "$BUILD_DIR/manifest.webmanifest"

cp "$APP_FAVICON" \
  "$BUILD_DIR/favicon.png"

rm -rf "$BUILD_DIR/icons"
mkdir -p "$BUILD_DIR/icons"

if [[ -d "$APP_ICONS" ]]; then
  cp -R "$APP_ICONS/." "$BUILD_DIR/icons/"
fi

echo "✅ Applied Web branding: $TENANT_ID / $APP_ID"
