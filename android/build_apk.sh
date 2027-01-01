#!/usr/bin/env bash
# 宋PLUS 养车记 · APK 构建脚本（不依赖 Gradle）
# 流程：aapt2（编译资源 + 打包 assets）→ javac → d8 → zipalign → apksigner
#
# 用法：
#   cd android && bash build_apk.sh
#   产物：../release/songplus-care-v<versionName>.apk
#
# 依赖（任选一种方式提供）：
#   1) 把工具放到仓库根目录的 sdk/ 下：
#        sdk/jdk/jdk-17.x.x/                JDK 17（含 javac、java、keytool）
#        sdk/bt/android-14/                 build-tools 34（含 aapt2、lib/d8.jar、zipalign、lib/apksigner.jar）
#        sdk/plat/android-34/android.jar    Android 14 平台 jar
#   2) 或者通过环境变量指定：
#        ANDROID_SDK_ROOT  SDK 根目录（默认 <repo>/sdk）
#        JDK_HOME          JDK 17 根目录
#        BUILD_TOOLS       build-tools 目录
#        PLATFORM_JAR      android.jar 路径
#        KEYSTORE          签名文件路径（默认 android/songplus.keystore）
#        KEYSTORE_PASS     签名库密码（首次生成后自动记在 <KEYSTORE>.pass，可不再传）
#        KEY_PASSWORD      签名私钥密码（默认与 KEYSTORE_PASS 相同）
#        KEY_ALIAS         签名别名（默认 songplus）
#   另需 PATH 中有 python（或 python3），用于把 classes.dex 写入 APK。
set -e
cd "$(dirname "$0")"
export MSYS_NO_PATHCONV=1 MSYS2_ARG_CONV_EXCL="*"
ROOT="$(pwd -W 2>/dev/null || pwd)"
WEB="$ROOT/.."

# 找可执行文件（兼容 Windows 的 .exe）
pick_exe() {
  if [ -x "$1" ]; then echo "$1"; elif [ -x "$1.exe" ]; then echo "$1.exe"; fi
}

PY="$(command -v python || command -v python3 || true)"
[ -n "$PY" ] || { echo "找不到 python，请先安装 Python 3"; exit 1; }

SDK="${ANDROID_SDK_ROOT:-$WEB/sdk}"

# build-tools
BT="${BUILD_TOOLS:-}"
if [ -z "$BT" ]; then
  for d in "$SDK/bt/android-14" "$SDK"/build-tools/34.0.0*; do
    if [ -d "$d" ]; then BT="$d"; break; fi
  done
fi
if [ -z "$BT" ] && [ -d "$SDK/build-tools" ]; then
  BT="$(ls -d "$SDK"/build-tools/* 2>/dev/null | sort -V | tail -1)"
fi
[ -n "$BT" ] || { echo "找不到 build-tools，请设置 BUILD_TOOLS，或把 build-tools 放到 $SDK 下"; exit 1; }
AAPT2="$(pick_exe "$BT/aapt2")"
ZIPALIGN="$(pick_exe "$BT/zipalign")"
[ -n "$AAPT2" ] && [ -n "$ZIPALIGN" ] || { echo "build-tools 目录不完整：$BT"; exit 1; }

# JDK
JDK="${JDK_HOME:-}"
if [ -z "$JDK" ]; then
  for d in "$SDK"/jdk/jdk-17* "$SDK"/jdk/*; do
    if [ -x "$d/bin/javac" ] || [ -x "$d/bin/javac.exe" ]; then JDK="$d"; break; fi
  done
fi
[ -n "$JDK" ] || { echo "找不到 JDK 17，请设置 JDK_HOME，或把 JDK 放到 $SDK/jdk 下"; exit 1; }
JAVA="$(pick_exe "$JDK/bin/java")"
JAVAC="$(pick_exe "$JDK/bin/javac")"
KEYTOOL="$(pick_exe "$JDK/bin/keytool")"
export JAVA_HOME="$JDK"

# android.jar
AJAR="${PLATFORM_JAR:-}"
if [ -z "$AJAR" ]; then
  for j in "$SDK/plat/android-34/android.jar" "$SDK/platforms/android-34/android.jar"; do
    if [ -f "$j" ]; then AJAR="$j"; break; fi
  done
fi
[ -n "$AJAR" ] && [ -f "$AJAR" ] || { echo "找不到 android.jar（platform-34），请设置 PLATFORM_JAR"; exit 1; }

# 版本号取自 AndroidManifest.xml
VER="$(grep -o 'android:versionName="[^"]*"' AndroidManifest.xml | head -1 | sed 's/.*="\([^"]*\)"/\1/')"

echo "[0/7] 同步网页资源"
rm -rf assets/www && mkdir -p assets/www/icons
cp "$WEB/index.html" "$WEB/sw.js" "$WEB/manifest.webmanifest" assets/www/
cp "$WEB"/icons/*.png assets/www/icons/
cp -R "$WEB/ocr" assets/www/
[ -d "$WEB/img" ] && cp -R "$WEB/img" assets/www/
true

rm -rf build
mkdir -p build/classes build/dex
echo "[1/7] aapt2 compile resources"
"$AAPT2" compile --dir res -o build/res.zip
echo "[2/7] aapt2 link (manifest + resources + assets)"
"$AAPT2" link -o build/base.apk -I "$AJAR" --manifest AndroidManifest.xml -R build/res.zip --auto-add-overlay -A assets
echo "[3/7] javac"
"$JAVAC" -encoding UTF-8 -source 1.8 -target 1.8 -Xlint:-options -bootclasspath "$AJAR" -classpath "$AJAR" -d build/classes $(find java -name '*.java')
echo "[4/7] d8"
"$JAVA" -cp "$BT/lib/d8.jar" com.android.tools.r8.D8 --release --lib "$AJAR" --min-api 24 --output build/dex $(find build/classes -name '*.class')
echo "[5/7] 写入 classes.dex"
"$PY" - <<'PY'
import zipfile, shutil
shutil.copy('build/base.apk', 'build/unaligned.apk')
with zipfile.ZipFile('build/unaligned.apk', 'a', zipfile.ZIP_DEFLATED) as z:
    z.write('build/dex/classes.dex', 'classes.dex')
print('  added classes.dex')
PY
echo "[6/7] zipalign"
"$ZIPALIGN" -f -p 4 build/unaligned.apk build/aligned.apk
echo "[7/7] 签名"
KS="${KEYSTORE:-$ROOT/songplus.keystore}"
KEY_ALIAS="${KEY_ALIAS:-songplus}"
if [ ! -f "$KS" ]; then
  # 首次构建：自动生成新的签名文件，随机密码写入 $KS.pass（已加入 .gitignore，请自行备份）
  KS_PASS="${KEYSTORE_PASS:-$(head -c 32 /dev/urandom | base64 | tr -dc 'A-Za-z0-9' | head -c 16)}"
  "$KEYTOOL" -genkeypair -keystore "$KS" -alias "$KEY_ALIAS" -keyalg RSA -keysize 2048 -validity 10000 \
    -storepass "$KS_PASS" -keypass "$KS_PASS" -dname "CN=SongPlus Care, OU=Personal, O=SongPlus, L=Guangzhou, C=CN" >/dev/null 2>&1
  printf '%s' "$KS_PASS" > "$KS.pass"
  echo "首次构建：已生成签名文件 $KS，密码保存在 $KS.pass"
  echo "注意：签名决定以后能否覆盖升级，请妥善备份；不要把 $KS 和 $KS.pass 提交到仓库。"
else
  KS_PASS="${KEYSTORE_PASS:-$(cat "$KS.pass" 2>/dev/null || true)}"
  [ -n "$KS_PASS" ] || { echo "请通过环境变量 KEYSTORE_PASS 提供签名密码（或把密码写入 $KS.pass）"; exit 1; }
fi
KEY_PASS="${KEY_PASSWORD:-$KS_PASS}"
"$JAVA" -jar "$BT/lib/apksigner.jar" sign --ks "$KS" --ks-key-alias "$KEY_ALIAS" \
  --ks-pass "pass:$KS_PASS" --key-pass "pass:$KEY_PASS" \
  --out build/songplus-care.apk build/aligned.apk
"$JAVA" -jar "$BT/lib/apksigner.jar" verify --print-certs build/songplus-care.apk | head -5
mkdir -p "$WEB/release"
OUT="$WEB/release/songplus-care-v${VER}.apk"
cp build/songplus-care.apk "$OUT"
echo "完成：$OUT"
