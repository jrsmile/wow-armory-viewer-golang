#!/usr/bin/env bash
# Builds build/armory-android.apk (Android 12+, API 31) for arm64-v8a and x86_64.
# Needs: JDK 17, Android SDK (platform 34, build-tools 34.0.0), NDK 27, Go, curl, zip.
set -euo pipefail

ROOT=$(cd "$(dirname "$0")/.." && pwd)
SDK=${ANDROID_HOME:-$HOME/Android/Sdk}
NDK=${ANDROID_NDK_HOME:-$SDK/ndk/27.2.12479018}
BT=$SDK/build-tools/34.0.0
JAR=$SDK/platforms/android-34/android.jar
export JAVA_HOME=${JAVA_HOME:-/usr/lib/jvm/java-17-openjdk}
TOOLCHAIN=$NDK/toolchains/llvm/prebuilt/linux-x86_64/bin
API=31
SDL_VERSION=2.32.10
SDL_SHA256=5f5993c530f084535c65a6879e9b26ad441169b3e25d789d83287040a9ca5165

WORK=$ROOT/build/android
SDL_SRC=$WORK/SDL2-$SDL_VERSION
mkdir -p "$WORK"

if [ ! -d "$SDL_SRC" ]; then
	curl --fail --location --retry 3 -o "$WORK/sdl.tgz" \
		"https://github.com/libsdl-org/SDL/releases/download/release-$SDL_VERSION/SDL2-$SDL_VERSION.tar.gz"
	echo "$SDL_SHA256  $WORK/sdl.tgz" | sha256sum --check -
	tar -C "$WORK" -xf "$WORK/sdl.tgz"
fi

rm -rf "$WORK/lib" "$WORK/apk"
mkdir -p "$WORK/apk"

declare -A GOARCHES=([arm64-v8a]=arm64 [x86_64]=amd64)
declare -A TRIPLES=([arm64-v8a]=aarch64-linux-android [x86_64]=x86_64-linux-android)

for abi in arm64-v8a x86_64; do
	out=$WORK/apk/lib/$abi
	mkdir -p "$out"
	"$NDK/ndk-build" -s -j"$(nproc)" NDK_PROJECT_PATH=null APP_BUILD_SCRIPT="$SDL_SRC/Android.mk" \
		APP_ABI=$abi APP_PLATFORM=android-$API APP_STL=c++_static \
		NDK_OUT="$WORK/obj-$abi" NDK_LIBS_OUT="$WORK/lib" >/dev/null
	cp "$WORK/lib/$abi/libSDL2.so" "$out/"
	(cd "$ROOT" && CGO_ENABLED=1 GOOS=android GOARCH=${GOARCHES[$abi]} \
		CC=$TOOLCHAIN/${TRIPLES[$abi]}$API-clang \
		go build -trimpath -buildmode=c-shared -ldflags='-s -w' -o "$out/libmain.so" ./cmd/armory)
	rm -f "$out/libmain.h"
done

mkdir -p "$WORK/classes" "$WORK/dex"
javac --release 8 -nowarn -classpath "$JAR" -d "$WORK/classes" \
	"$SDL_SRC"/android-project/app/src/main/java/org/libsdl/app/*.java \
	"$ROOT"/android/java/com/jrsmile/armory/*.java 2>&1 | grep -v '^Note:' || true
"$BT/d8" --min-api $API --lib "$JAR" --output "$WORK/dex" $(find "$WORK/classes" -name '*.class')

"$BT/aapt2" link -o "$WORK/unsigned.apk" --manifest "$ROOT/android/AndroidManifest.xml" \
	-I "$JAR" --min-sdk-version $API --target-sdk-version 34
cp "$WORK/dex/classes.dex" "$WORK/apk/"
(cd "$WORK/apk" && zip -q -r "$WORK/unsigned.apk" classes.dex lib)

"$BT/zipalign" -f -p 4 "$WORK/unsigned.apk" "$WORK/aligned.apk"
KEYSTORE=${ARMORY_KEYSTORE:-$HOME/.android/debug.keystore}
KS_ALIAS=${ARMORY_KS_ALIAS:-androiddebugkey}
KS_PASS=${ARMORY_KS_PASS:-android}
if [ ! -f "$KEYSTORE" ]; then
	mkdir -p "$(dirname "$KEYSTORE")"
	"$JAVA_HOME/bin/keytool" -genkeypair -keystore "$KEYSTORE" -alias "$KS_ALIAS" \
		-storepass "$KS_PASS" -keypass "$KS_PASS" -keyalg RSA -keysize 2048 -validity 10000 \
		-dname "CN=Android Debug,O=Android,C=US"
fi
"$BT/apksigner" sign --ks "$KEYSTORE" --ks-key-alias "$KS_ALIAS" \
	--ks-pass "pass:$KS_PASS" --key-pass "pass:$KS_PASS" \
	--out "$ROOT/build/armory-android.apk" "$WORK/aligned.apk"
"$BT/apksigner" verify "$ROOT/build/armory-android.apk"
echo "built build/armory-android.apk"
