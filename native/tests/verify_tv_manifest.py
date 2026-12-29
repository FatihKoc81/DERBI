#!/usr/bin/env python3
from pathlib import Path
import re, sys, zipfile
from PIL import Image

text = Path(sys.argv[1]).read_text()
apk = sys.argv[2]
resources = Path(sys.argv[3]).read_text()
assert 'com.derbi.mobile.test' in text
version_name, version_code = sys.argv[4:6] if len(sys.argv) >= 6 else ('3.41.1', '91')
assert re.search(r'android:versionName[^\n]*"' + re.escape(version_name) + '"', text), version_name
assert re.search(r'android:versionCode[^\n]*0x0*' + format(int(version_code), "x") + r'\b', text, re.I), version_code
assert 'android.intent.category.LEANBACK_LAUNCHER' in text
assert 'android.intent.category.LAUNCHER' in text
assert 'android.intent.category.HOME' not in text
assert 'android:banner' in text, "missing TV banner reference"
assert re.search(r'android:xlargeScreens[^\n]*(?:0xffffffff|true)',text), "TV display size not supported"
chunks = re.split(r'\n\s*E: ', text)
for name in ('android.hardware.touchscreen','android.software.leanback','android.hardware.gamepad','android.hardware.vulkan.version'):
    c = next((x for x in chunks if x.startswith('uses-feature') and f'"{name}"' in x),None)
    if name=='android.hardware.vulkan.version' and c is None:
        continue # no required Vulkan feature at all is also correct
    assert c is not None and re.search(r'android:required[^\n]*(?:0x0\b|"false")',c), (name,c)
    print('TV feature optional:',name)
with zipfile.ZipFile(apk) as z:
    names=z.namelist()
    # New Gradle/aapt2 optimizes resource paths. Resolve the exact manifest resource ID,
    # not the source filename, then verify its packaged PNG dimensions.
    ids = set(re.findall(r'android:banner[^\n]*=@(0x[0-9a-fA-F]+)',text))
    assert len(ids)==1, ("TV banner ID",ids)
    rid=next(iter(ids))
    blocks=re.split(r'(?=\bresource\s+0x[0-9a-fA-F]+\s+)',resources)
    banner_block=next((b for b in blocks if re.match(r'\bresource\s+'+re.escape(rid)+r'\s+',b)),None)
    assert banner_block and "derbi_tv_banner" in banner_block, ("banner resource ID cannot resolve",rid)
    paths=re.findall(r'\(file\)\s+([^\s]+)',banner_block)
    assert paths, ("banner file not in resources",banner_block)
    for banner in paths:
        assert banner in names, ("banner APK file missing",banner)
        with z.open(banner) as f:
            assert Image.open(f).size==(320,180),'TV banner must be 320x180'
    print("TV banner resource",rid,paths,"320x180")
    assert any(n=='lib/x86/libgodot_android.so' for n in names), 'TV emulator ABI missing'
    assert any(n=='lib/arm64-v8a/libgodot_android.so' for n in names), 'ARM TV/phone ABI missing'
print("DERBI TV MANIFEST PASS: Leanback/phone launches, banner 320x180, touch optional, no HOME takeover")
