"""Launch the actual app on an isolated GitHub-hosted iOS simulator, without signing or accounts."""
import json
import os
from pathlib import Path
import re
import subprocess
import time

def run(*args, **kwargs):
    return subprocess.run(args, check=True, text=True, **kwargs)

assert os.environ.get('GITHUB_ACTIONS') == 'true', 'Use only on disposable GitHub-hosted runners'
runtimes = json.loads(subprocess.check_output(['xcrun', 'simctl', 'list', 'devices', 'available', '--json']))['devices']
choices = []
for runtime, devices in runtimes.items():
    version = tuple(int(x) for x in re.findall(r'\d+', runtime.rsplit('iOS-', 1)[-1]))
    for device in devices:
        if 'iOS-' in runtime and device['name'].startswith('iPhone'):
            choices.append((version, device))
assert choices, 'Runner has no iPhone simulator runtime; infrastructure requires attention'
version, device = max(choices, key=lambda item: item[0])
assert version[0] >= 27, 'SDK 27 regression requires iOS 27 or later runtime'
udid = device['udid']
if device['state'] != 'Booted':
    run('xcrun', 'simctl', 'boot', udid)
run('xcrun', 'simctl', 'bootstatus', udid, '-b')
run('flutter', 'build', 'ios', '--debug', '--config-only', '--target', 'lib/main.dart')
run('pod', 'install', cwd='ios')
derived = '/tmp/enzily-ci-ios'
run('xcodebuild', '-workspace', 'ios/Runner.xcworkspace', '-scheme', 'Runner',
    '-configuration', 'Debug', '-sdk', 'iphonesimulator',
    '-destination', 'platform=iOS Simulator,id=' + udid, '-derivedDataPath', derived,
    'ARCHS=arm64', 'ONLY_ACTIVE_ARCH=YES', 'FLUTTER_TARGET=lib/main.dart', 'CODE_SIGNING_ALLOWED=NO', 'build')
app = derived + '/Build/Products/Debug-iphonesimulator/Runner.app'
run('xcrun', 'simctl', 'install', udid, app)
for attempt in range(3):
    output = subprocess.check_output(['xcrun', 'simctl', 'launch', '--terminate-running-process', udid, 'com.enzily.app'], text=True)
    pid = int(output.strip().rsplit(':', 1)[-1])
    time.sleep(10)
    command = subprocess.check_output(['ps', '-p', str(pid), '-o', 'command='], text=True)
    assert 'Runner.app/Runner' in command, 'App exited or process identity changed'
    print(f'PASS: main.dart cold launch {attempt + 1}, alive after 10 seconds on iOS {version}')
# Foldable simulators expose more than one display; choose the primary display explicitly.
run('xcrun', 'simctl', 'io', udid, 'screenshot', '--display=1', '/tmp/enzily-ios-launch.png')
