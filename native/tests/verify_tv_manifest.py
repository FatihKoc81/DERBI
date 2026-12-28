#!/usr/bin/env python3
from pathlib import Path
import re, sys, zipfile
from PIL import Image

text = Path(sys.argv[1]).read_text()
apk = sys.argv[2]
assert 'com.derbi.mobile.test' in text
assert 'android:versionName' in text and '"3.40.5"' in text
assert 'android:versionCode' in text and '0x55' in text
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
    banner=next((n for n in names if 'derbi_tv_banner' in n and n.endswith('.png')),None)
    assert banner, 'banner PNG not packaged'
    with z.open(banner) as f:
        assert Image.open(f).size==(320,180),'TV banner must be 320x180'
    assert any(n=='lib/x86/libgodot_android.so' for n in names), 'TV emulator ABI missing'
    assert any(n=='lib/arm64-v8a/libgodot_android.so' for n in names), 'ARM TV/phone ABI missing'
print("DERBI TV MANIFEST PASS: Leanback/phone launches, banner 320x180, touch optional, no HOME takeover")
