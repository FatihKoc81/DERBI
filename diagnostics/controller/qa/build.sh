#!/bin/bash
set -euo pipefail
cd diagnostics/controller
sdk="$ANDROID_HOME"
bt="$sdk/build-tools/34.0.0"
android="$sdk/platforms/android-36/android.jar"
mkdir -p qa/classes qa/dex qa/appclasses qa/appdex qa/compiled
curl --fail --location --silent --show-error https://github.com/google/bundletool/releases/download/1.18.2/bundletool-all-1.18.2.jar -o qa/bundletool.jar
javac -source 8 -target 8 -classpath "$android" -d qa/appclasses $(find src -name '*.java')
"$bt/d8" --lib "$android" --min-api 24 --output qa/appdex $(find qa/appclasses -name '*.class')
"$bt/aapt2" compile --dir res -o qa/compiled/resources.zip
"$bt/aapt2" link --proto-format -I "$android" --manifest AndroidManifest.xml --min-sdk-version 24 --target-sdk-version 36 -o qa/compiled/resources.apk qa/compiled/resources.zip
python - <<'PY'
from zipfile import ZipFile
with ZipFile('qa/compiled/resources.apk') as z,ZipFile('qa/base.zip','w') as out:
 for i in z.infolist():
  name=i.filename
  if name=='AndroidManifest.xml': out.writestr('manifest/AndroidManifest.xml',z.read(name))
  elif name=='resources.pb' or name.startswith('res/'): out.writestr(name,z.read(name))
 out.write('qa/appdex/classes.dex','dex/classes.dex')
PY
java -jar qa/bundletool.jar build-bundle --modules=qa/base.zip --output=qa/rebuilt.aab
java -jar qa/bundletool.jar validate --bundle=qa/rebuilt.aab
python - <<'PY'
import zipfile,hashlib
expected={'BundleConfig.pb': '7b4d6741a3f6d81cd3b51bb7a6191cbd5343fe0eba7aa6a8be2485c0a2ed014e', 'base/res/drawable/banner.png': 'fb8f57a82b0b00019bedd7d5188c430c8249706d53fda25810e9f1e7638c4bd3', 'base/res/drawable/icon.png': '9849c4d773ff7e183d98c5c960a42fa1f7afc2f21189619969ff2d135ddb0b5b', 'base/res/xml/mapper_service.xml': '7398b2e7561e339e221bfc378ea13ee6acb6d5ee92bc74f95f3f730f5c46ef55', 'base/dex/classes.dex': 'a496442d3e839a0e4dd08d48757393d17c61050c849a8092ec31170207e61366', 'base/manifest/AndroidManifest.xml': '391c83c02048f3e4aa3791eb4f4e636517bf61f84ed5badbe0152bc33f57384a', 'base/resources.pb': 'bb1c34c92f29ab8535c16932239a04ed7b5521d0df665b3665ed8f0d60523cf8'}
with zipfile.ZipFile('qa/rebuilt.aab') as z:
 got={n:hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist()}
assert expected==got,(expected,got)
print('PASS exact every unsigned bundle entry, including all DEX, manifest and resources',got)
PY
# Disposable CI-only QA debug signer. Never the owner upload key. APKs stay on runner.
keytool -genkeypair -keystore qa/ephemeral.p12 -storetype PKCS12 -storepass android -keypass android -alias qa -keyalg RSA -keysize 2048 -validity 1 -dname CN=Disposable-CI-QA >/dev/null 2>&1
java -jar qa/bundletool.jar build-apks --bundle=qa/rebuilt.aab --output=qa/qa.apks --mode=universal --ks=qa/ephemeral.p12 --ks-pass=pass:android --ks-key-alias=qa --key-pass=pass:android
unzip -p qa/qa.apks universal.apk > qa/Controller-1.0.0-QA.apk
# The successor is CI-only; no APK is uploaded or distributed.
sed 's/android:versionCode="1"/android:versionCode="2"/;s/android:versionName="1.0.0"/android:versionName="1.0.1-qa"/' AndroidManifest.xml > qa/manifest-upgrade.xml
"$bt/aapt2" link --proto-format -I "$android" --manifest qa/manifest-upgrade.xml --min-sdk-version 24 --target-sdk-version 36 -o qa/compiled/resources-upgrade.apk qa/compiled/resources.zip
python - <<'PYA'
from zipfile import ZipFile
with ZipFile('qa/compiled/resources-upgrade.apk') as z,ZipFile('qa/base-upgrade.zip','w') as out:
 for i in z.infolist():
  name=i.filename
  if name=='AndroidManifest.xml': out.writestr('manifest/AndroidManifest.xml',z.read(name))
  elif name=='resources.pb' or name.startswith('res/'): out.writestr(name,z.read(name))
 out.write('qa/appdex/classes.dex','dex/classes.dex')
PYA
java -jar qa/bundletool.jar build-bundle --modules=qa/base-upgrade.zip --output=qa/upgrade.aab
java -jar qa/bundletool.jar build-apks --bundle=qa/upgrade.aab --output=qa/upgrade.apks --mode=universal --ks=qa/ephemeral.p12 --ks-pass=pass:android --ks-key-alias=qa --key-pass=pass:android
unzip -p qa/upgrade.apks universal.apk > qa/Controller-1.0.1-CI-UPGRADE.apk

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
