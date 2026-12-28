#!/bin/bash
set -euo pipefail
cd diagnostics/f-kol-play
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
expected={
 'BundleConfig.pb':'7b4d6741a3f6d81cd3b51bb7a6191cbd5343fe0eba7aa6a8be2485c0a2ed014e',
 'base/res/drawable/banner.png':'9e04421300b68d85846100abd8ddbf98de59731b8bc700861cd8b9d79ec3c533',
 'base/res/drawable/icon.png':'793eae5a9e2d80fb5e8988cf108e4c5824eb634e90fa82a7cd9dfb1562771aa3',
 'base/res/xml/mapper_service.xml':'7398b2e7561e339e221bfc378ea13ee6acb6d5ee92bc74f95f3f730f5c46ef55',
 'base/dex/classes.dex':'3b4c2979fe249854aa82efe87758342b16d951f4574fe6d4567c7ab56a3af047',
 'base/manifest/AndroidManifest.xml':'3fc58922394e331340d6afd0db03a52d4308f0ad2255952787521372f68a28fa',
 'base/resources.pb':'2c564c31f7ec6a931a8ac81f2bd00940e2ebfacb3ee6e9dddab8155e19badee7'}
with zipfile.ZipFile('qa/rebuilt.aab') as z:
 got={n:hashlib.sha256(z.read(n)).hexdigest() for n in z.namelist()}
assert expected==got,(expected,got)
print('PASS exact every unsigned bundle entry, including all DEX, manifest and resources',got)
PY
# Disposable CI-only QA debug signer. Never the owner upload key. APKs stay on runner.
keytool -genkeypair -keystore qa/ephemeral.p12 -storetype PKCS12 -storepass android -keypass android -alias qa -keyalg RSA -keysize 2048 -validity 1 -dname CN=Disposable-CI-QA >/dev/null 2>&1
java -jar qa/bundletool.jar build-apks --bundle=qa/rebuilt.aab --output=qa/qa.apks --mode=universal --ks=qa/ephemeral.p12 --ks-pass=pass:android --ks-key-alias=qa --key-pass=pass:android
unzip -p qa/qa.apks universal.apk > qa/F-KOL-1.1.2-QA.apk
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
