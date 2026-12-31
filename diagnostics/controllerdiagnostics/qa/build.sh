#!/bin/bash
set -euo pipefail
cd diagnostics/controllerdiagnostics
sdk="$ANDROID_HOME"; bt="$sdk/build-tools/34.0.0"; android="$sdk/platforms/android-36/android.jar"
mkdir -p qa/current/classes qa/current/dex qa/probe-classes qa/probe-dex qa/parser-test
curl -fsSL https://github.com/google/bundletool/releases/download/1.18.2/bundletool-all-1.18.2.jar -o qa/bundletool.jar
echo '378b5434cd1378bef6b2bc527b8c7f0ff2584b273830335bce54d6d0813c8584  qa/bundletool.jar' | sha256sum -c -
javac -source 8 -target 8 -classpath "$android" -d qa/current/classes $(find src -name '*.java')
"$bt/d8" --lib "$android" --min-api 24 --output qa/current/dex $(find qa/current/classes -name '*.class')
"$bt/aapt2" compile --dir res -o qa/current/resources.zip
"$bt/aapt2" link --proto-format -I "$android" --manifest AndroidManifest.xml --min-sdk-version 24 --target-sdk-version 36 -o qa/current/resources.apk qa/current/resources.zip
python3 - <<'PY'
from pathlib import Path
from zipfile import ZipFile
p=Path('qa/current')
with ZipFile(p/'resources.apk') as z,ZipFile(p/'base.zip','w') as out:
 for i in z.infolist():
  n=i.filename
  if n=='AndroidManifest.xml':out.writestr('manifest/AndroidManifest.xml',z.read(n))
  elif n=='resources.pb' or n.startswith('res/'):out.writestr(n,z.read(n))
 out.write(p/'dex/classes.dex','dex/classes.dex')
PY
java -jar qa/bundletool.jar build-bundle --modules=qa/current/base.zip --output=qa/current/app.aab
java -jar qa/bundletool.jar validate --bundle=qa/current/app.aab
java -jar qa/bundletool.jar dump manifest --bundle=qa/current/app.aab --module=base > qa/current/manifest.xml
python3 - <<'PY'
import xml.etree.ElementTree as E
r=E.parse('qa/current/manifest.xml').getroot();a='{http://schemas.android.com/apk/res/android}'
assert r.get('package')=='com.fatihkoc.controllerdiagnostics.test' and r.get(a+'versionCode')=='2' and r.get(a+'versionName')=='1.0.2-Input-Test'
assert not r.findall('uses-permission')
s=r.findall('application/service');assert len(s)==1 and s[0].get(a+'permission')=='android.permission.BIND_ACCESSIBILITY_SERVICE' and s[0].get(a+'name')=='com.fatihkoc.controllerdiagnostics.ShortcutGuardService'
assert r.find('uses-sdk').get(a+'minSdkVersion')=='24' and r.find('uses-sdk').get(a+'targetSdkVersion')=='36'
print('PASS distinct package/version, no broad permissions, exactly scoped accessibility service, min24 target36')
PY
javac -source 8 -target 8 -d qa/parser-test src/com/fatihkoc/controllerdiagnostics/UsbGamepadReport.java qa/UsbGamepadReportTest.java
java -cp qa/parser-test com.fatihkoc.controllerdiagnostics.UsbGamepadReportTest
javac -source 8 -target 8 -d qa/parser-test src/com/fatihkoc/controllerdiagnostics/T3SessionClock.java qa/T3SessionClockTest.java
java -cp qa/parser-test com.fatihkoc.controllerdiagnostics.T3SessionClockTest
sha256sum qa/current/app.aab | tee qa/current/app.aab.sha256
keytool -genkeypair -keystore qa/ephemeral.p12 -storetype PKCS12 -storepass android -keypass android -alias qa -keyalg RSA -keysize 2048 -validity 1 -dname CN=Disposable-CI-QA >/dev/null 2>&1
java -jar qa/bundletool.jar build-apks --bundle=qa/current/app.aab --output=qa/current/app.apks --mode=universal --ks=qa/ephemeral.p12 --ks-pass=pass:android --ks-key-alias=qa --key-pass=pass:android
unzip -p qa/current/app.apks universal.apk > qa/current/app.apk
javac -source 8 -target 8 -classpath "$android" -d qa/probe-classes qa/UiProbe.java
"$bt/d8" --lib "$android" --min-api 24 --output qa/probe-dex $(find qa/probe-classes -name '*.class')
"$bt/aapt" package -f -M qa/AndroidManifest.xml -I "$android" -F qa/probe-unsigned.apk
(cd qa/probe-dex; "$bt/aapt" add ../probe-unsigned.apk classes.dex)
"$bt/zipalign" -f 4 qa/probe-unsigned.apk qa/probe-aligned.apk
"$bt/apksigner" sign --ks qa/ephemeral.p12 --ks-pass pass:android --ks-key-alias qa --key-pass pass:android --out qa/probe.apk qa/probe-aligned.apk
rm qa/ephemeral.p12
if [[ "$PHYSICAL" == 1 ]];then
 ndk="$(find "$ANDROID_HOME/ndk" -mindepth 1 -maxdepth 1 -type d | sort -V | tail -1)"
 "$ndk/toolchains/llvm/prebuilt/linux-x86_64/bin/x86_64-linux-android24-clang" -O2 qa/virtual_pad.c -o qa/virtual_pad
fi
