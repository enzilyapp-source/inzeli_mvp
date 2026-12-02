"""Catch the SDK 27 startup regression before shipping. Does not replace a device launch test."""
import plistlib
from pathlib import Path
root = Path(__file__).resolve().parents[1]
with (root / "ios/Runner/Info.plist").open("rb") as stream:
    plist = plistlib.load(stream)
scenes = plist["UIApplicationSceneManifest"]["UISceneConfigurations"]["UIWindowSceneSessionRoleApplication"]
assert any(scene.get("UISceneDelegateClassName") == "FlutterSceneDelegate" for scene in scenes), "Missing Flutter scene delegate"
source = (root / "ios/Runner/AppDelegate.swift").read_text()
assert "FlutterImplicitEngineDelegate" in source, "Missing implicit engine lifecycle"
assert "didInitializeImplicitFlutterEngine" in source, "Missing plugin registration callback"
assert "engineBridge.pluginRegistry" in source, "Plugins must register with the scene engine"
print("PASS: scene lifecycle and plugin registration guard")
