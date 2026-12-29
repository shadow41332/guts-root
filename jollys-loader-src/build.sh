#!/bin/bash
# Jollys Loader - Build Script
# Builds APK using Android SDK tools

set -e

PROJ_DIR="$(cd "$(dirname "$0")" && pwd)"
SDK="/opt/android-sdk"
BUILD_TOOLS="$SDK/build-tools/34.0.0"
PLATFORM="$SDK/platforms/android-32/android.jar"

AAPT2="$BUILD_TOOLS/aapt2"
D8="$BUILD_TOOLS/d8"
ZIPALIGN="$BUILD_TOOLS/zipalign"
APKSIGNER="$BUILD_TOOLS/apksigner"

OUT="$PROJ_DIR/build"
GEN="$OUT/gen"
OBJ="$OUT/obj"
APK_UNSIGNED="$OUT/jollys-loader-unsigned.apk"
APK_ALIGNED="$OUT/jollys-loader-aligned.apk"
APK_FINAL="$PROJ_DIR/jollys-loader.apk"
KEYSTORE="$OUT/debug.keystore"

echo "=== Jollys Loader Build ==="
echo "Project: $PROJ_DIR"

rm -rf "$OUT"
mkdir -p "$GEN" "$OBJ"

# Step 1: Compile resources
echo "[1/6] Compiling resources..."
"$AAPT2" compile --dir "$PROJ_DIR/res" -o "$OBJ/res.zip"

# Step 2: Link resources + generate R.java
echo "[2/6] Linking resources..."
"$AAPT2" link \
    -I "$PLATFORM" \
    --manifest "$PROJ_DIR/AndroidManifest.xml" \
    --java "$GEN" \
    -o "$APK_UNSIGNED" \
    --auto-add-overlay \
    "$OBJ/res.zip"

# Step 3: Compile Java
echo "[3/6] Compiling Java..."
mkdir -p "$OBJ/classes"
find "$GEN" -name "*.java" > "$OBJ/sources.txt"
find "$PROJ_DIR/src" -name "*.java" >> "$OBJ/sources.txt"
javac -source 1.8 -target 1.8 \
    -classpath "$PLATFORM" \
    -d "$OBJ/classes" \
    @"$OBJ/sources.txt" 2>&1

# Step 4: DEX
echo "[4/6] Creating DEX..."
"$D8" --release \
    --lib "$PLATFORM" \
    --output "$OBJ" \
    $(find "$OBJ/classes" -name "*.class")

# Add DEX + assets to APK
cp "$APK_UNSIGNED" "$APK_UNSIGNED.tmp"
cd "$OBJ" && zip -j "$APK_UNSIGNED.tmp" classes.dex && cd "$PROJ_DIR"

# Add assets
if [ -d "$PROJ_DIR/assets" ]; then
    cd "$PROJ_DIR" && zip -r "$APK_UNSIGNED.tmp" assets/ && cd "$PROJ_DIR"
fi

mv "$APK_UNSIGNED.tmp" "$APK_UNSIGNED"

# Step 5: Align
echo "[5/6] Aligning..."
"$ZIPALIGN" -f 4 "$APK_UNSIGNED" "$APK_ALIGNED"

# Step 6: Sign
echo "[6/6] Signing..."
if [ ! -f "$KEYSTORE" ]; then
    keytool -genkeypair -v \
        -keystore "$KEYSTORE" \
        -alias jl \
        -keyalg RSA -keysize 2048 \
        -validity 10000 \
        -storepass jollysloader \
        -keypass jollysloader \
        -dname "CN=Jolly,OU=NM,O=Null Meridian Interactive,L=VR,ST=NA,C=US"
fi

"$APKSIGNER" sign \
    --ks "$KEYSTORE" \
    --ks-key-alias jl \
    --ks-pass pass:jollysloader \
    --key-pass pass:jollysloader \
    --out "$APK_FINAL" \
    "$APK_ALIGNED"

# Verify
"$APKSIGNER" verify --print-certs "$APK_FINAL" 2>&1 | head -3

SIZE=$(stat -c%s "$APK_FINAL" 2>/dev/null || stat -f%z "$APK_FINAL" 2>/dev/null)
echo ""
echo "=== BUILD COMPLETE ==="
echo "APK: $APK_FINAL"
echo "Size: $SIZE bytes"
echo "Package: com.nullmeridian.jloader"
