#!/bin/bash

set -eu

if [ "$#" -lt 4 ] || [ "$#" -gt 5 ]; then
    echo "Usage: $0 <keystore_path> <store_password> <key_password> <key_alias> [apk_subdir]"
    exit 1
fi
if [ -z "$1" ] || [ -z "$2" ] || [ -z "$3" ] || [ -z "$4" ]; then
    echo "Usage: $0 <keystore_path> <store_password> <key_password> <key_alias> [apk_subdir]"
    exit 1
fi

set -u

KEYSTORE_PATH="$1"
STORE_PASSWORD="$2"
KEY_PASSWORD="$3"
KEY_ALIAS="$4"
APK_DIR="${5:-app/build/outputs/apk}"

if [ -z "${ANDROID_SDK_ROOT:-}" ]; then
    for candidate in "$ANDROID_HOME" "$HOME/Android/Sdk" "/usr/local/lib/android/sdk" "/opt/android-sdk"; do
        if [ -d "$candidate/build-tools" ]; then
            ANDROID_SDK_ROOT="$candidate"
            break
        fi
    done
    if [ -z "${ANDROID_SDK_ROOT:-}" ]; then
        echo "Error: ANDROID_SDK_ROOT is not set and could not be auto-detected"
        exit 1
    fi
    echo "Auto-detected ANDROID_SDK_ROOT=$ANDROID_SDK_ROOT"
fi

BUILD_TOOLS="$ANDROID_SDK_ROOT/build-tools/34.0.0"
if [ ! -x "$BUILD_TOOLS/zipalign" ]; then
    # Fall back to the newest build-tools available
    BUILD_TOOLS=$(find "$ANDROID_SDK_ROOT/build-tools" -maxdepth 1 -type d | sort -V | tail -1)
    echo "Using build-tools: $BUILD_TOOLS"
fi

ARCHS=("arm64-v8a:arm64" "aarch64:arm64" "armeabi-v7a:armv7" "x86_64:x86_64")

if [ -n "${SIGN_DEBUG:-}" ]; then
  pattern="*-debug.apk"
  echo "Signing debug APKs"
else
  pattern="*-release-unsigned.apk"
  echo "Signing release APKs"
fi

mkdir -p signed
signed_count=0

for entry in "${ARCHS[@]}"; do
  abi="${entry%%:*}"
  label="${entry##*:}"

  unsigned_apk=$(find "$APK_DIR" -name "*${abi}*" -name "$pattern" 2>/dev/null | head -1)
  if [ -z "$unsigned_apk" ]; then
    echo "No APK found for $abi, skipping"
    continue
  fi

  VERSION_NAME=$(aapt dump badging "$unsigned_apk" | grep -oP "versionName='\K(.*?)'" | tr -d "'")
  echo "Signing APK: $unsigned_apk"

  aligned_apk="$(mktemp -d)/aligned.apk"
  $BUILD_TOOLS/zipalign 4 "$unsigned_apk" "$aligned_apk"

  signed_fname="signed/translator-${label}-${VERSION_NAME}.apk"
  rm -f "$signed_fname"
  $BUILD_TOOLS/apksigner sign \
      --ks "$KEYSTORE_PATH" \
      --ks-pass pass:"$STORE_PASSWORD" \
      --ks-key-alias "$KEY_ALIAS" \
      --key-pass pass:"$KEY_PASSWORD" \
      --out "$signed_fname" \
      "$aligned_apk"

  echo "APK successfully signed: $signed_fname"
  signed_count=$((signed_count + 1))
  rm -f "$aligned_apk" && rmdir "$(dirname "$aligned_apk")"
done

if [ "$signed_count" -eq 0 ]; then
  echo "No APKs found to sign"
  exit 1
fi

echo "Signed $signed_count APK(s)"
