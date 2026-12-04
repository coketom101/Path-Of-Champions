#!/usr/bin/env bash
# Fallback for building the APK where the Android SDK cannot be downloaded (dl.google.com blocked, as in the cloud
# build environment): makes a tiny "SDK" with an apksigner stand-in (mini_sdk/Signer.java on apksig 2.3.0 from Maven
# Central, v2 signing only) and a stub adb, which is all Godot's prebuilt-template Android export needs.
#   tools/android/make_mini_sdk.sh [dir]   then   ANDROID_HOME=<dir> tools/android/build_apk.sh out.apk
# Also point Godot's editor setting export/android/android_sdk_path at <dir>. Use a real SDK when you have one.
set -euo pipefail
DIR=${1:-$HOME/.cache/poc-mini-android-sdk}
HERE=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$DIR/lib" "$DIR/platform-tools" "$DIR/build-tools/35.0.0"
JAR="$DIR/lib/apksig-2.3.0.jar"
for i in 1 2 3 4 5; do
	[ -s "$JAR" ] && break
	curl -sSfL -o "$JAR" https://repo1.maven.org/maven2/com/android/tools/build/apksig/2.3.0/apksig-2.3.0.jar || sleep $((i * 5))
done
javac -cp "$JAR" -d "$DIR/lib" "$HERE/mini_sdk/Signer.java"
cat > "$DIR/build-tools/35.0.0/apksigner" <<SH
#!/bin/sh
exec java --add-exports java.base/sun.security.x509=ALL-UNNAMED -cp "$JAR:$DIR/lib" Signer "\$@"
SH
printf '#!/bin/sh\necho "Android Debug Bridge version 1.0.41 (stub)"\n' > "$DIR/platform-tools/adb"
chmod +x "$DIR/build-tools/35.0.0/apksigner" "$DIR/platform-tools/adb"
echo "Mini SDK ready in $DIR"
