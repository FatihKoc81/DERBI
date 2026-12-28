#!/usr/bin/env python3
"""Narrow Test APK manifest change for Android TV, without changing phone/game code."""
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

ANDROID = "http://schemas.android.com/apk/res/android"
TOOLS = "http://schemas.android.com/tools"
ET.register_namespace("android", ANDROID)
ET.register_namespace("tools", TOOLS)

def android(attr):
    return "{" + ANDROID + "}" + attr

def optional_feature(root, name):
    nodes = [n for n in root.findall("uses-feature") if n.get(android("name")) == name]
    assert len(nodes) <= 1, f"Unexpected duplicate feature: {name}"
    if nodes:
        item = nodes[0]
    else:
        item = ET.Element("uses-feature")
        item.set(android("name"), name)
        app = root.find("application")
        root.insert(list(root).index(app), item)
    item.set(android("required"), "false")

def patch(path, generated):
    tree = ET.parse(path)
    root = tree.getroot()
    app = root.find("application")
    assert app is not None
    activities = [n for n in app.findall("activity") if n.get(android("name")) in (".GodotApp", "com.godot.game.GodotApp")]
    assert len(activities) == 1, "Missing GodotApp activity"
    activity = activities[0]
    app.set(android("banner"), "@drawable/derbi_tv_banner")
    activity.set(android("banner"), "@drawable/derbi_tv_banner")
    for name in ("android.hardware.touchscreen", "android.software.leanback", "android.hardware.gamepad"):
        optional_feature(root, name)
    if generated:
        # Godot 4.5.1 declares mobile/Vulkan required despite the project enabling GLES fallback.
        # Keep Vulkan on capable phones but allow Android TV hardware with OpenGL ES 3.
        for feature in root.findall("uses-feature"):
            if feature.get(android("name")) == "android.hardware.vulkan.version":
                feature.set(android("required"), "false")
        categories = {
            n.get(android("name")) for f in activity.findall("intent-filter")
            for n in f.findall("category")
        }
        assert "android.intent.category.LAUNCHER" in categories
        assert "android.intent.category.LEANBACK_LAUNCHER" in categories
        assert "android.intent.category.HOME" not in categories
    tree.write(path, encoding="utf-8", xml_declaration=True)

if __name__ == "__main__":
    mode, path = sys.argv[1:]
    assert mode in ("base", "generated")
    patch(Path(path), mode == "generated")
    print("DERBI TV manifest patch:", mode, "complete")
