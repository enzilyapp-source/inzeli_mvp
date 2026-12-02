"""Generate a throwaway signing identity only on disposable GitHub runners. No store upload."""
import os
from pathlib import Path
import subprocess
import tempfile
assert os.environ.get('GITHUB_ACTIONS') == 'true', 'CI runners only'
properties = Path('android/key.properties')
assert not properties.exists(), 'Never overwrite developer signing configuration'
keystore = Path(tempfile.mkdtemp(prefix='enzily-ci-')) / 'test.jks'
subprocess.run(['keytool', '-genkeypair', '-noprompt', '-keystore', str(keystore),
               '-storepass', 'ci-only-password', '-keypass', 'ci-only-password',
               '-alias', 'ci', '-keyalg', 'RSA', '-keysize', '2048', '-validity', '1',
               '-dname', 'CN=Disposable Enzily CI'], check=True)
properties.write_text(f'storeFile={keystore}\nstorePassword=ci-only-password\nkeyAlias=ci\nkeyPassword=ci-only-password\n')
print('Disposable test signing configured; not suitable for Google Play')
