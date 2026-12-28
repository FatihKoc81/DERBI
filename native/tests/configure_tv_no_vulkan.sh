#!/usr/bin/env bash
set -euo pipefail
# This is a disposable CI Android TV emulator, booted with the Vulkan emulator
# feature disabled. Some system images still advertise stale Vulkan permission
# XML. If so, neutralize only those static feature declarations for this test.
# Never do this on a user's device.
test "$(adb shell getprop ro.kernel.qemu | tr -d '\r')" = 1
mkdir -p tv-evidence
adb shell pm list features > tv-evidence/pre-fixture-features.txt
if grep -q 'android.hardware.vulkan.version' tv-evidence/pre-fixture-features.txt; then
  adb root
  adb wait-for-device
  adb shell id | grep -q 'uid=0'
  adb shell 'find /system/etc/permissions /vendor/etc/permissions /product/etc/permissions /odm/etc/permissions /system_ext/etc/permissions -name "*vulkan*.xml" 2>/dev/null || true' | tr -d '\r' > tv-evidence/stale-vulkan-feature-files.txt
  test -s tv-evidence/stale-vulkan-feature-files.txt
  printf '%s\n' '<?xml version="1.0" encoding="utf-8"?>' '<permissions />' > /tmp/derbi-empty-vulkan-feature.xml
  adb push /tmp/derbi-empty-vulkan-feature.xml /data/local/tmp/derbi-empty-vulkan-feature.xml
  adb shell chmod 644 /data/local/tmp/derbi-empty-vulkan-feature.xml
  adb shell stop
  while IFS= read -r p; do
    case "$p" in */etc/permissions/*vulkan*.xml) ;; *) exit 1;; esac
    adb shell mount --bind /data/local/tmp/derbi-empty-vulkan-feature.xml "$p"
  done < tv-evidence/stale-vulkan-feature-files.txt
  adb shell start
  for i in $(seq 1 60); do
    if adb shell pm list features > tv-evidence/emulator-features.txt 2>&1 && grep -q 'android.software.leanback' tv-evidence/emulator-features.txt; then break;fi
    sleep 2
  done
fi
adb shell pm list features | tee tv-evidence/no-vulkan-features.txt
grep -q 'android.software.leanback' tv-evidence/no-vulkan-features.txt
! grep -q 'android.hardware.vulkan.version' tv-evidence/no-vulkan-features.txt
echo "Disposable TV emulator has no advertised Vulkan hardware feature"
