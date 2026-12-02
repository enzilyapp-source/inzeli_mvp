"""Apply public Google callback IDs / Apple entitlement only after owner activation.
No private keys, client secrets, or tokens belong in this project or mobile bundle.
"""
import argparse
import plistlib
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('--google-ios-client-id')
p.add_argument('--enable-apple',action='store_true')
p.add_argument('--dry-run',action='store_true')
a=p.parse_args()
root=Path(__file__).resolve().parents[1]
if a.google_ios_client_id:
    client=a.google_ios_client_id.strip()
    if not client.endswith('.apps.googleusercontent.com') or any(c.isspace() for c in client):
        raise SystemExit('Expected a public Google iOS client ID, not a client secret.')
    file=root/'ios/Runner/Info.plist'
    data=plistlib.loads(file.read_bytes())
    data['GIDClientID']=client
    callbacks=[x for x in data.get('CFBundleURLTypes',[]) if x.get('CFBundleURLName')!='enzily.google.signin']
    callbacks.append({'CFBundleURLName':'enzily.google.signin','CFBundleURLSchemes':['.'.join(reversed(client.split('.')))]})
    data['CFBundleURLTypes']=callbacks
    if not a.dry_run:file.write_bytes(plistlib.dumps(data,sort_keys=False))
    print('Google public iOS callback configuration prepared.')
if a.enable_apple:
    file=root/'ios/Runner/Runner.entitlements'
    data=plistlib.loads(file.read_bytes());data['com.apple.developer.applesignin']=['Default']
    if not a.dry_run:file.write_bytes(plistlib.dumps(data,sort_keys=False))
    print('Apple entitlement prepared; the developer App ID and provisioning profile must enable it first.')
if not a.google_ios_client_id and not a.enable_apple:p.error('Choose --google-ios-client-id or --enable-apple.')
