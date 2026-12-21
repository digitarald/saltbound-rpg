#!/usr/bin/env python3
"""Install the checksum-pinned official Linux engine and web templates for CI."""
import hashlib
import json
import os
from pathlib import Path
import platform
import shutil
import subprocess
import tempfile
import urllib.request
import zipfile

from web import ROOT, setup_templates


def download(url, destination, expected):
    digest = hashlib.sha256()
    request = urllib.request.Request(url, headers={'User-Agent': 'Saltbound-GitHub-Actions'})
    with urllib.request.urlopen(request, timeout=120) as response, destination.open('wb') as output:
        while True:
            chunk = response.read(1024 * 1024)
            if not chunk:
                break
            digest.update(chunk)
            output.write(chunk)
    if digest.hexdigest() != expected:
        raise RuntimeError('Official release checksum mismatch: ' + destination.name)


def main():
    if platform.system() != 'Linux' or platform.machine() not in ('x86_64', 'AMD64'):
        raise RuntimeError('This installer targets Linux x86_64 CI. Use your local Godot installation on macOS.')
    lock = json.loads((ROOT / '.github/godot-release.json').read_text())
    version = (ROOT / '.godot-version').read_text().strip()
    if lock['version'] != version:
        raise RuntimeError('Update .github/godot-release.json checksums when changing .godot-version.')
    executable = ROOT / '.build/ci/godot'
    templates = ROOT / '.web-templates'
    base = 'https://github.com/godotengine/godot-builds/releases/download/' + version + '-stable/'
    with tempfile.TemporaryDirectory(prefix='saltbound-engine-') as temporary:
        temporary = Path(temporary)
        if not executable.is_file():
            name = 'Godot_v%s-stable_linux.x86_64.zip' % version
            archive = temporary / name
            download(base + name, archive, lock['linux_sha256'])
            executable.parent.mkdir(parents=True, exist_ok=True)
            with zipfile.ZipFile(archive) as source, executable.open('wb') as output:
                with source.open(name[:-4]) as binary:
                    shutil.copyfileobj(binary, output)
            executable.chmod(0o755)
        actual = subprocess.check_output([str(executable), '--version'], text=True).strip()
        if not actual.startswith(version + '.stable.'):
            raise RuntimeError('Cached engine version does not match the release lock.')
        if not all((templates / name).is_file() for name in ('web_nothreads_debug.zip', 'web_nothreads_release.zip')):
            name = 'Godot_v%s-stable_export_templates.tpz' % version
            archive = temporary / name
            download(base + name, archive, lock['templates_sha256'])
            setup_templates(archive)
    if os.environ.get('GITHUB_PATH'):
        with open(os.environ['GITHUB_PATH'], 'a') as output:
            output.write(str(executable.parent) + '\n')
    print('Ready: ' + actual)


if __name__ == '__main__':
    main()
