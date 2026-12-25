#!/usr/bin/env python3
"""Writes export_presets.cfg, the build settings for every platform, from one
short description.  python3 tools/make_presets.py
Edit this file, not export_presets.cfg. The version comes from project.godot."""
import os, re

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
version = re.search(r'config/version="([^"]+)"', open(os.path.join(ROOT, "project.godot")).read())[1]
major, minor, patch = (int(n) for n in version.split("."))
code = major * 10000 + minor * 100 + patch
APP = "com.chandanbsd.kempunela"
NAME = "Chowka Bara Kempu Nela"
RIGHTS = "Copyright 2026 chandanbsd"
# Godot will not make an iPhone project without a team. Zeros do for the simulator.
TEAM = os.environ.get("APPLE_TEAM_ID") or "0000000000"
NETWORK = "Used to play with friends on the same Wi-Fi. Nothing leaves your network."
# Godot's own code can use these, so Apple wants a reason even though the game never asks.
UNUSED = "The game does not use the %s."
PLIST = f"<key>NSLocalNetworkUsageDescription</key><string>{NETWORK}</string><key>ITSAppUsesNonExemptEncryption</key><false/><key>CFBundleLocalizations</key><array><string>en</string><string>kn</string></array>"

windows = lambda arch: {
    "binary_format/embed_pck": True, "binary_format/architecture": arch,
    "application/icon": "res://icons/windows.ico", "application/modify_resources": True,
    "application/file_version": version + ".0", "application/product_version": version + ".0",
    "application/company_name": "chandanbsd", "application/product_name": "Chowka Bara: Kempu Nela",
    "application/file_description": "Chowka Bara: Kempu Nela", "application/copyright": RIGHTS,
}
linux = lambda arch: {"binary_format/embed_pck": True, "binary_format/architecture": arch}
android = {
    "architectures/armeabi-v7a": True, "architectures/arm64-v8a": True, "architectures/x86": False,
    "version/code": code, "version/name": version, "package/unique_name": APP, "package/name": "Chowka Bara",
    "package/signed": True, "package/app_category": 2,  # game
    "launcher_icons/main_192x192": "res://icons/android_192.png",
    "launcher_icons/adaptive_foreground_432x432": "res://icons/android_front.png",
    "launcher_icons/adaptive_background_432x432": "res://icons/android_back.png",
    "launcher_icons/adaptive_monochrome_432x432": "res://icons/android_mono.png",
    "screen/background_color": "Color(0.16, 0.045, 0.03, 1)", "splash_screen/background_color": "Color(0.16, 0.045, 0.03, 1)",
    "screen/immersive_mode": True, "screen/edge_to_edge": True,
    "user_data_backup/allow": False, "permissions/internet": True, "permissions/access_network_state": True,
}
PRESETS = [
    ("macOS", "macOS", "mac/ChowkaBara.zip", {
        "export/distribution_type": 1, "binary_format/architecture": "universal",
        "application/icon": "res://icons/macos.icns", "application/bundle_identifier": APP,
        "application/app_category": "Board-games", "application/short_version": version, "application/version": str(code),
        "application/copyright": RIGHTS, "application/additional_plist_content": PLIST,
        "codesign/codesign": 3, "codesign/identity": "-", "codesign/apple_team_id": TEAM if TEAM != "0000000000" else "",
        "codesign/entitlements/app_sandbox/enabled": True,
        "codesign/entitlements/app_sandbox/network_client": True, "codesign/entitlements/app_sandbox/network_server": True,
        "notarization/notarization": 0,
    }),
    ("iOS", "iOS", "ios/ChowkaBara.ipa", {
        "application/app_store_team_id": TEAM, "application/bundle_identifier": APP, "application/export_project_only": True,
        "application/short_version": version, "application/version": str(code), "application/targeted_device_family": 2,
        "application/additional_plist_content": PLIST, "application/delete_old_export_files_unconditionally": True,
        "privacy/camera_usage_description": UNUSED % "camera", "privacy/microphone_usage_description": UNUSED % "microphone",
        "privacy/photolibrary_usage_description": UNUSED % "photo library",
        "icons/icon_1024x1024": "res://icons/icon.png", "icons/icon_1024x1024_dark": "res://icons/ios_dark.png",
        "icons/icon_1024x1024_tinted": "res://icons/ios_tinted.png",
        "storyboard/use_custom_bg_color": True, "storyboard/custom_bg_color": "Color(0.16, 0.045, 0.03, 1)",
    }),
    ("Android", "Android", "android/ChowkaBara.apk", android | {"architectures/x86_64": False}),
    ("Android Play", "Android", "android/ChowkaBara.aab", android | {
        "architectures/x86_64": True, "gradle_build/use_gradle_build": True, "gradle_build/export_format": 1,
    }),
    ("Windows", "Windows Desktop", "windows/ChowkaBara.exe", windows("x86_64")),
    ("Windows ARM", "Windows Desktop", "windows-arm/ChowkaBara.exe", windows("arm64")),
    ("Linux", "Linux", "linux/ChowkaBara.x86_64", linux("x86_64")),
    ("Linux ARM", "Linux", "linux-arm/ChowkaBara.arm64", linux("arm64")),
]
SKIP = "tests/*,tools/*,server/*,rooms/*,store-assets/*,icons/android*,icons/ios*,icons/mac*,icons/play*,icons/linux*,icons/windows*"


def written(value):
    if isinstance(value, bool):
        return "true" if value else "false"
    if isinstance(value, int) or str(value).startswith("Color("):
        return str(value)
    return '"' + str(value).replace('"', '\\"') + '"'


out = ["; Made by tools/make_presets.py. Change that, not this.\n"]
for i, (name, platform, path, options) in enumerate(PRESETS):
    # Prepares the graphics code while building: 6 seconds to the first picture
    # on Android instead of 40. Not on macOS, where it saves nothing and one
    # piece fails to load, nor on Windows, which needs a Windows computer for it.
    options["shader_baker/enabled"] = platform not in ("Windows Desktop", "macOS")
    head = {"name": name, "platform": platform, "runnable": name in ("macOS", "iOS", "Android", "Windows", "Linux"),
            "export_filter": "all_resources", "include_filter": "assets/fonts/*.txt", "exclude_filter": SKIP,
            "export_path": "build/" + path}
    out.append(f"[preset.{i}]\n\n" + "\n".join(f"{k}={written(v)}" for k, v in head.items()) + "\n")
    out.append(f"[preset.{i}.options]\n\n" + "\n".join(f"{k}={written(v)}" for k, v in options.items()) + "\n")
open(os.path.join(ROOT, "export_presets.cfg"), "w").write("\n".join(out))
print("export_presets.cfg for version", version, "code", code)
