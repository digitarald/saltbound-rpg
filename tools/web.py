#!/usr/bin/env python3
"""Saltbound's web workflow. Python standard library; no npm or native packaging."""
import argparse
import functools
import hashlib
import http.server
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import zipfile

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / '.build'
WEB = BUILD / 'web'
VERSION = (ROOT / '.godot-version').read_text().strip()
TEMPLATES = ('web_nothreads_debug.zip', 'web_nothreads_release.zip')


def godot(explicit=None):
    executable = explicit or os.environ.get('GODOT') or shutil.which('godot') or shutil.which('godot4')
    if not executable and Path('/Applications/Godot.app/Contents/MacOS/Godot').is_file():
        executable = '/Applications/Godot.app/Contents/MacOS/Godot'
    if not executable:
        raise RuntimeError('Install Godot %s Standard, or set GODOT to its executable.' % VERSION)
    actual = subprocess.check_output([executable, '--version'], text=True).strip()
    if not actual.startswith(VERSION + '.stable.'):
        raise RuntimeError('Expected Godot %s stable; found %s. Keep editor and templates matched.' % (VERSION, actual))
    return executable


def setup_templates(archive):
    target = ROOT / '.web-templates'
    with zipfile.ZipFile(archive) as source:
        if source.read('templates/version.txt').decode().strip() != VERSION + '.stable':
            raise RuntimeError('Export templates must match Godot ' + VERSION)
        contents = {name: source.read('templates/' + name) for name in TEMPLATES}
    target.mkdir(exist_ok=True)
    for name, data in contents.items():
        (target / name).write_bytes(data)
    print('Installed only the two web templates in .web-templates/.')


def require_templates():
    target = ROOT / '.web-templates'
    if all((target / name).is_file() for name in TEMPLATES):
        return
    # Reuse an editor-installed template set; never write outside this project.
    candidates = [
        Path.home() / 'Library/Application Support/Godot/export_templates',
        Path(os.environ.get('XDG_DATA_HOME', str(Path.home() / '.local/share'))) / 'godot/export_templates',
        Path(os.environ.get('APPDATA', str(Path.home()))) / 'Godot/export_templates',
    ]
    for base in candidates:
        source = base / (VERSION + '.stable')
        if all((source / name).is_file() for name in TEMPLATES):
            target.mkdir(exist_ok=True)
            for name in TEMPLATES:
                shutil.copyfile(source / name, target / name)
            return
    raise RuntimeError('Install matching templates in Godot, or run:\n'
                       '  python3 tools/web.py setup /path/to/Godot_v%s-stable_export_templates.tpz\n'
                       'Download: https://godotengine.org/download/archive/%s-stable/' % (VERSION, VERSION))


def run_engine(executable, name, arguments, editor=False, project=ROOT):
    logs = BUILD / 'logs'
    logs.mkdir(parents=True, exist_ok=True)
    command = [executable, '--headless', '--path', str(project), '--log-file', str(logs / (name + '-engine.log'))] + arguments
    result = subprocess.run(command, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=240)
    output = result.stdout
    (logs / (name + '.log')).write_text(output)
    # Sandboxed editors may be unable to persist help/settings outside the project.
    # Those optional caches must not hide unrelated import or export failures.
    optional_caches = ('editor_doc_cache-', 'editor_settings-', 'Cannot save editor help cache',
                       'Could not create ObjectDB Snapshots directory')
    errors = [line for line in output.splitlines() if 'ERROR:' in line
              and not (editor and any(cache in line for cache in optional_caches))]
    failed = result.returncode or errors or 'Parse Error:' in output or 'FAIL ' in output
    if failed:
        print(output)
        raise RuntimeError('%s failed; see %s' % (name, logs / (name + '.log')))
    results = [line for line in output.splitlines() if line.startswith('SALTBOUND_')]
    print('\n'.join(results) if results else name + ': passed', flush=True)


def build(executable, debug=False):
    require_templates()
    voice_manifest = ROOT / 'assets/voice/manifest.json'
    if voice_manifest.exists() or any((ROOT / 'assets/voice').glob('*.mp3')):
        # Auditions are local work. A release with voices must cover every branch.
        subprocess.run([sys.executable, str(ROOT / 'tools/voice/record.py'), 'check', '--godot', executable], check=True)
    WEB.mkdir(parents=True, exist_ok=True)
    run_engine(executable, 'import', ['--editor', '--quit'], editor=True)
    run_engine(executable, 'export', ['--export-debug' if debug else '--export-release', 'Web', str(WEB / 'index.html')], editor=True)
    required = ('index.html', 'index.js', 'index.wasm', 'index.pck')
    if not all((WEB / name).is_file() and (WEB / name).stat().st_size > 0 for name in required):
        raise RuntimeError('The web export is incomplete.')
    if '$GODOT_' in (WEB / 'index.html').read_text():
        raise RuntimeError('Unresolved HTML export placeholders.')
    probe = BUILD / 'pack-check'
    probe.mkdir(exist_ok=True)
    run_engine(executable, 'web-pack', ['--main-pack', str(WEB / 'index.pck'),
               '--script', str(ROOT / 'tools/check_export.gd'), '--',
               '--expect-voice' if voice_manifest.exists() else '--text-only'], project=probe)
    shutil.copyfile(ROOT / 'web/_headers', WEB / '_headers')
    notices = [ROOT / path for path in ('LICENSE', 'docs/CREDITS.md', 'docs/GODOT-LICENSES.txt',
               'assets/fonts/OFL.txt', 'assets/materials/SOURCES.md')]
    notices += sorted((ROOT / 'assets/characters/licenses').glob('*.txt'))
    (WEB / 'credits.txt').write_text('\n\n'.join(str(path.relative_to(ROOT)) + '\n\n' + path.read_text() for path in notices))
    manifest = {name: {'bytes': (WEB / name).stat().st_size,
                      'sha256': hashlib.sha256((WEB / name).read_bytes()).hexdigest()} for name in required}
    (BUILD / 'web-manifest.json').write_text(json.dumps(manifest, indent=2) + '\n')
    archive = BUILD / 'Saltbound-web.zip'
    with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED) as output:
        for path in sorted(WEB.iterdir()):
            if path.is_file(): output.write(path, path.name)
    print('Web build: %s\nPublish the contents of this directory to a static HTTPS host.\nArchive: %s' % (WEB, archive))


class PreviewHandler(http.server.SimpleHTTPRequestHandler):
    extensions_map = {**http.server.SimpleHTTPRequestHandler.extensions_map,
                      '.wasm': 'application/wasm', '.pck': 'application/octet-stream',
                      '.js': 'application/javascript', '.html': 'text/html; charset=utf-8'}

    def end_headers(self):
        self.send_header('Cache-Control', 'no-cache')
        self.send_header('X-Content-Type-Options', 'nosniff')
        super().end_headers()


def serve(port):
    if not (WEB / 'index.html').is_file():
        raise RuntimeError('Run python3 tools/web.py build first.')
    handler = functools.partial(PreviewHandler, directory=str(WEB))
    with http.server.ThreadingHTTPServer(('127.0.0.1', port), handler) as server:
        print('Play at http://127.0.0.1:%d · Ctrl+C stops the preview.' % server.server_port, flush=True)
        try: server.serve_forever()
        except KeyboardInterrupt: pass


def test(executable, full=False):
    for folder in ['', 'animation', 'v1.3/controls', 'v1.3/ui', 'v1.3/story', 'v1.3/world', 'v1.3/combat', 'web']:
        (BUILD / 'test-results' / folder).mkdir(parents=True, exist_ok=True)
    run_engine(executable, 'import', ['--editor', '--quit'], editor=True)
    # Use simulated frame time so scene startup/load cannot skip the fade midpoint.
    run_engine(executable, 'web-contract', ['--fixed-fps', '60', '--script', 'res://tests/web_contract.gd', '--', '--warmup'])
    run_engine(executable, 'topography-restore', ['--script', 'res://tests/topography_restore.gd'])
    run_engine(executable, 'voice', ['--script', 'res://tests/voice_test.gd'])
    for suite in ('chapter_voice_test', 'council_voice_test', 'dialogue_camera_test', 'dialogue_performance_test', 'acoustics_test', 'sound_test',
                  'night_sound_test', 'shore_sound_test', 'village_sound_test', 'combat_sound_test'):
        run_engine(executable, suite, ['--script', 'res://tests/' + suite + '.gd'])
    subprocess.run([sys.executable, str(ROOT / 'tests/test_voice_pipeline.py')], check=True)
    subprocess.run([sys.executable, str(ROOT / 'tests/test_conversations.py')], check=True)
    for suite in ('combat_test', 'scenes_test', 'villagers_test', 'nights_test', 'low_road_test', 'council_test'):
        run_engine(executable, suite, ['--fixed-fps', '60', '--script', 'res://tests/' + suite + '.gd'])
    run_engine(executable, 'controls', ['--script', 'res://tests/controls_test.gd'])
    run_engine(executable, 'integration', ['--', '--autotest'])
    if full:
        for suite in ('animation_regression', 'fixes_controls', 'fixes_combat', 'fixes_story', 'fixes_world', 'fixes_ui'):
            run_engine(executable, suite, ['--script', 'res://tests/' + suite + '.gd'])
        run_engine(executable, 'smoke-isolation', ['--script', 'res://tests/fixes_story.gd', '--', '--smoketest'])
        for affinity in range(3):
            run_engine(executable, 'route-' + str(affinity), ['--fixed-fps', '60', '--', '--routetest', '--route-affinity=' + str(affinity)])
    print('Reports: ' + str(BUILD / 'test-results'))


def source_archive():
    BUILD.mkdir(exist_ok=True)
    archive = BUILD / 'Saltbound-source-web.zip'
    with zipfile.ZipFile(archive, 'w', zipfile.ZIP_DEFLATED) as output:
        for path in sorted(ROOT.rglob('*')):
            relative = path.relative_to(ROOT)
            if not path.is_file() or {'.godot', '.git', '.build', '.web-templates', '__pycache__'}.intersection(relative.parts): continue
            if path.is_symlink() or path.suffix in ('.log', '.pyc') or path.name == '.DS_Store' or path.name.startswith('.env'): continue
            output.write(path, str(Path('saltbound') / relative))
        for path in sorted((BUILD / 'test-results').rglob('*.json')):
            if any(word in path.name for word in ('save', 'settings', 'fixture')): continue
            output.write(path, 'verification/' + str(path.relative_to(BUILD / 'test-results')))
        if (BUILD / 'web-manifest.json').exists(): output.write(BUILD / 'web-manifest.json', 'verification/web-manifest.json')
    print('Editable source: ' + str(archive))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--godot', help='Path to a matching Godot Standard executable')
    commands = parser.add_subparsers(dest='command', required=True)
    commands.add_parser('doctor', help='Check engine and export prerequisites')
    commands.add_parser('setup', help='Extract just web templates from the official .tpz').add_argument('archive', type=Path)
    for name in ('build', 'dev'):
        sub = commands.add_parser(name, help='Export the static site' if name == 'build' else 'Build and serve the game locally')
        sub.add_argument('--debug', action='store_true')
        if name == 'dev': sub.add_argument('--port', type=int, default=8060)
    commands.add_parser('serve', help='Serve the existing build').add_argument('--port', type=int, default=8060)
    commands.add_parser('test', help='Run isolated game regression checks').add_argument('--full', action='store_true')
    commands.add_parser('source', help='Package editable source and verification')
    args = parser.parse_args()
    try:
        if args.command == 'setup': setup_templates(args.archive)
        elif args.command == 'serve': serve(args.port)
        elif args.command == 'source': source_archive()
        else:
            executable = godot(args.godot)
            if args.command == 'doctor':
                require_templates()
                print('Ready: Godot %s, single-threaded web templates, Python %s.' % (VERSION, sys.version.split()[0]))
            elif args.command == 'test': test(executable, args.full)
            else:
                build(executable, args.debug)
                if args.command == 'dev': serve(args.port)
    except (RuntimeError, OSError, KeyError, zipfile.BadZipFile, subprocess.SubprocessError) as error:
        parser.exit(1, str(error) + '\n')


if __name__ == '__main__': main()
