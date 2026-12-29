#!/bin/bash
set -euo pipefail
cd diagnostics/controller
sdk="$ANDROID_HOME"
bt="$sdk/build-tools/34.0.0"
android="$sdk/platforms/android-36/android.jar"
mkdir -p qa/classes qa/dex
curl --fail --location --silent --show-error https://github.com/google/bundletool/releases/download/1.18.2/bundletool-all-1.18.2.jar -o qa/bundletool.jar
make_bundle(){
 local source="$1" out="$PWD/$2" root="$PWD"
 mkdir -p "$out/classes" "$out/dex"
 # aapt2 serializes source paths in resources.pb: compile relative res/ paths
 # exactly as the original locally signed bundle for each source tree.
 (
 cd "$source"
 javac -source 8 -target 8 -classpath "$android" -d "$out/classes" $(find src -name '*.java')
 "$bt/d8" --lib "$android" --min-api 24 --output "$out/dex" $(find "$out/classes" -name '*.class')
 "$bt/aapt2" compile --dir res -o "$out/resources.zip"
 "$bt/aapt2" link --proto-format -I "$android" --manifest AndroidManifest.xml --min-sdk-version 24 --target-sdk-version 36 -o "$out/resources.apk" "$out/resources.zip"
 )
 python - "$out" <<'PYB'
import sys
from pathlib import Path
from zipfile import ZipFile
p=Path(sys.argv[1])
with ZipFile(p/'resources.apk') as z,ZipFile(p/'base.zip','w') as out:
 for i in z.infolist():
  n=i.filename
  if n=='AndroidManifest.xml':out.writestr('manifest/AndroidManifest.xml',z.read(n))
  elif n=='resources.pb' or n.startswith('res/'):out.writestr(n,z.read(n))
 out.write(p/'dex/classes.dex','dex/classes.dex')
PYB
 java -jar qa/bundletool.jar build-bundle --modules="$out/base.zip" --output="$out/app.aab"
 java -jar qa/bundletool.jar validate --bundle="$out/app.aab"
}
make_bundle . qa/current
make_bundle "$GITHUB_WORKSPACE/prior-controller-checkout/diagnostics/controller" qa/previous
python - <<'PYA'
import zipfile,hashlib
expected_old={'BundleConfig.pb': '7b4d6741a3f6d81cd3b51bb7a6191cbd5343fe0eba7aa6a8be2485c0a2ed014e', 'base/res/drawable/banner.png': 'fb8f57a82b0b00019bedd7d5188c430c8249706d53fda25810e9f1e7638c4bd3', 'base/res/drawable/icon.png': '9849c4d773ff7e183d98c5c960a42fa1f7afc2f21189619969ff2d135ddb0b5b', 'base/res/xml/mapper_service.xml': '7398b2e7561e339e221bfc378ea13ee6acb6d5ee92bc74f95f3f730f5c46ef55', 'base/dex/classes.dex': '24b1912b510dee4dea5bace20224f62275ad351ac2c15e8c34393ff012f2f03a', 'base/manifest/AndroidManifest.xml': '6e168ddb1f29527dc2bbbfb9d1a3b8a47b45d426350adc349ffdfb27e0058299', 'base/resources.pb': 'bb1c34c92f29ab8535c16932239a04ed7b5521d0df665b3665ed8f0d60523cf8'}
expected_new={'BundleConfig.pb': '7b4d6741a3f6d81cd3b51bb7a6191cbd5343fe0eba7aa6a8be2485c0a2ed014e', 'base/res/drawable/banner.png': 'c190fe127ac8005372938d1b717773e828db86637a8f4a67c566135b1e2d83ab', 'base/res/drawable/icon.png': '1da208a90f9e35c63ce93ceff954f64a71ee2cd3f872dd0f9613691ab91d91df', 'base/res/xml/mapper_service.xml': '7398b2e7561e339e221bfc378ea13ee6acb6d5ee92bc74f95f3f730f5c46ef55', 'base/dex/classes.dex': '73d93d138f310d58add30c60bf6ad1f1a2d7e3d5097f9b8b6924f43854f9bc00', 'base/manifest/AndroidManifest.xml': 'd62b28514dacb6e30dafb62f8365085e85636f6cdde20194d74a7fd87a4cb663', 'base/resources.pb': 'bb1c34c92f29ab8535c16932239a04ed7b5521d0df665b3665ed8f0d60523cf8'}
for path,expected in [('qa/previous/app.aab',expected_new)]:
 with zipfile.ZipFile(path) as z:
  got={n:hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist()}
 assert expected==got,(path,expected,got)
 print("PASS exact payload",path,got)
PYA
mkdir -p qa/parser-test
javac -source 8 -target 8 -d qa/parser-test src/com/fatihkoc/controller/UsbGamepadReport.java qa/UsbGamepadReportTest.java
java -cp qa/parser-test com.fatihkoc.controller.UsbGamepadReportTest
sha256sum qa/current/app.aab | tee qa/current/app.aab.sha256
# CI-only signing identity, never the owner's private upload key.
keytool -genkeypair -keystore qa/ephemeral.p12 -storetype PKCS12 -storepass android -keypass android -alias qa -keyalg RSA -keysize 2048 -validity 1 -dname CN=Disposable-CI-QA >/dev/null 2>&1
for variant in previous current;do
 java -jar qa/bundletool.jar build-apks --bundle=qa/$variant/app.aab --output=qa/$variant/app.apks --mode=universal --ks=qa/ephemeral.p12 --ks-pass=pass:android --ks-key-alias=qa --key-pass=pass:android
 unzip -p qa/$variant/app.apks universal.apk > qa/$variant/app.apk
done
javac -source 8 -target 8 -classpath "$android" -d qa/classes qa/UiProbe.java
"$bt/d8" --lib "$android" --min-api 24 --output qa/dex $(find qa/classes -name '*.class')
"$bt/aapt" package -f -M qa/AndroidManifest.xml -I "$android" -F qa/probe-unsigned.apk
(cd qa/dex;"$bt/aapt" add ../probe-unsigned.apk classes.dex)
"$bt/zipalign" -f 4 qa/probe-unsigned.apk qa/probe-aligned.apk
"$bt/apksigner" sign --ks qa/ephemeral.p12 --ks-pass pass:android --ks-key-alias qa --key-pass pass:android --out qa/probe.apk qa/probe-aligned.apk
rm qa/ephemeral.p12
if [[ "$PHYSICAL" == 1 ]];then
  ndk="$(find "$ANDROID_HOME/ndk" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)"
  "$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/x86_64-linux-android24-clang" -O2 qa/virtual_pad.c -o qa/virtual_pad
fi
