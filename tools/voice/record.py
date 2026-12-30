#!/usr/bin/env python3
"""Direct, record and validate Saltbound's cast. Standard library + Godot + ffmpeg.

Plan/check never contact a service. Record uses OPENAI_API_KEY only on this machine;
the web game ships ordinary MP3 files and never calls OpenAI.
"""
import argparse
from array import array
import base64
import hashlib
import io
import json
import math
import os
from pathlib import Path
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import unicodedata
import urllib.error
import urllib.request
import wave

ROOT = Path(__file__).resolve().parents[2]
WORK = ROOT / '.build' / 'voice'
ASSETS = ROOT / 'assets' / 'voice'
MODEL = 'gpt-audio-1.5'
CAST = {
    'narrator': ('cedar', 'An intimate storyteller, grounded and observant. Dry wit lands lightly. '
                 'Speak to one person beside a fire, never an epic movie-trailer announcer.'),
    'ione': ('marin', 'Ione, an adult lighthouse keeper who uses they/them pronouns. '
             'Warm, slightly husky, conversational, quick dry humor. Courage costs them effort. '
             'Affection is tentative and freely offered, never seductive or possessive.'),
    'thessa': ('sage', 'Thessa, an adult daughter of Poseidon, exhausted after protecting a village '
               'that imprisoned her. A grounded human voice underneath strain. Defiant dignity, '
               'fragile breath, no monster filter, no melodramatic sobbing.'),
    'mara': ('coral', 'Mara, an adult camp medic and old friend, they/them. Bright, quick, familiar. '
             'A joke covers a real worried question. Turn practical and reassuring when it matters.'),
    'chiron': ('ash', 'An original performance of a wise, patient mentor reading a personal letter. '
               'Steady, humane, gently authoritative. The recipient matters more than their mission.'),
    'oracle': ('ballad', 'A quiet oracle delivering four consequential lines. Lucid, unhurried, '
               'almost musical cadence without singing. Leave the listener freedom to choose.'),
}
BASE_DIRECTION = (
    'Record ONLY the supplied script verbatim as an expressive English game voice performance. '
    'No introduction, commentary, extra words, sound effects, music, or spoken stage directions. '
    'These are fictional adult characters. Use your own original delivery, not an impersonation '
    'of any real actor or existing film performance. Natural breaths and emotional changes are '
    'welcome; every scripted word must remain intact. Keep a consistent voice across takes. '
    'Pronunciations: Ione eye-OH-nee; Thessa THESS-uh; Nacre NAY-ker; Chiron KYE-ron; '
    'Hecate HEK-uh-tee; Styx sticks; drachma DRAK-muh. '
)


def digest(value):
    return hashlib.sha256(value.encode('utf-8')).hexdigest()


def words(text):
    text = unicodedata.normalize('NFKC', text).casefold().replace('’', "'")
    # Punctuation and typographic apostrophes are editorial, not dialogue changes.
    return re.findall(r"[a-z0-9]+", text.replace("'", ''))


def spoken(text):
    return (text.replace("You're {hero}? ", '')
            .replace('And {hero}?', 'And listen.')
            .replace("{hero}'s story", 'Your story')
            .strip(' \n“”'))


def mood(context, actor):
    if actor == 'ione':
        return {
            'keeper': 'A guarded welcome: test whether this stranger will listen before drawing a sword.',
            'keeper_bargain': 'Admit a painful history; shame gives way to a small stubborn hope.',
            'keeper_guidance': 'Clear practical directions, with confidence in the listener.',
            'keeper_truth': 'The truth finally spoken aloud. Grief turns into a decision to act.',
            'companion': 'A private moment. Offer kindness with no obligation. Let warmth through the defenses.',
            'farewell': 'Morning after a terrible night. Tired relief, a small smile, an open future.',
        }.get(context, 'Warm and present.')
    if actor == 'thessa':
        return {
            'echo': 'Reach for a memory that slips away. The unfinished final phrase catches in the breath.',
            'altar': 'Ask a real, frightened question. Who will protect everyone if you finally stop?',
            'guardian': 'The repeated words are an exhausted attempt to be believed. The plea becomes very human.',
            'guardian_choice': 'The rage is gone. Discover the sound of the sea again, then state your limit clearly.',
            'ending_sever': 'One lucid, soft sentence. No bitterness, no flourish. Let the final word rest.',
        }.get(context, 'Quiet dignity beneath exhaustion.')
    if actor == 'mara':
        return 'You have just connected over a shaky magical call. Let your voice brighten when you see your friend, then lean in close to give advice.'
    if context.startswith('ending') or context == 'farewell':
        return 'Make room for the aftermath. Tender, clear, bittersweet, without announcing a moral.'
    if context == 'arrival':
        return 'Invite the listener into a beautiful, uneasy place. A small amused turn on the ferry timetable.'
    if context in ('guardian', 'guardian_choice', 'echo', 'altar'):
        return 'Lower the voice slightly; observe with compassion. Tension comes from restraint, not volume.'
    return 'Natural spoken storytelling. Give important discoveries a little space, without slowing every sentence.'


# These beats need different emotional turns even within one conversation.
BEATS = {
    'Last night I watched': 'You saw this yourself. A pause before the last sentence. Almost laugh at the impossible tenderness of it.',
    'We used to sing': 'Keep the memory fond, then drop your eyes at the mention of your uncle. Speak the line, unpitched.',
    'Thessa. Gods': 'Try her name carefully for the first time in years. Take a breath, relief surprising you.',
    'Those chains?': 'A confession. Your own family did this. Speak low and close.',
    "I'll get everyone uphill": 'Make the decision in the moment. Exhale. A promise to this one person.',
    'I kept them safe.': 'The first time is an accusation through clenched teeth. The second is to yourself, much softer.',
    'Please.': 'A single breath after Please. Be quiet, human and very clear.',
    'I can hear the sea': 'The unexpected joy of hearing the water. Let a silence open up before the last three words.',
    'I cannot carry': 'Give a friend permission to let you go. Steady and clear. Nothing left to prove.',
    'My mother said': 'Share something you have not told anyone in years. Ease into a smile.',
    "I'd like to notice": 'Risk asking for something. A little catch before the conditional, giving them room to say no.',
    'I slept through': 'This is a private joke. Still astonished that you were allowed to rest.',
    'First time in nine': 'A half smile on the first word. The relief finally lands.',
    'Across the harbor': 'Pause to count the flashes. You recognize the signal and the memory warms your voice.',
    'Please tell me': 'You see your friend dripping wet. Tease them gently, already checking for injuries.',
    'Wait. Bronze': 'A thought suddenly clicks. Speak quickly then slow right down for the promise.',
}


def pieces(context, body):
    """Explicit casting rules distinguish dialogue from quotes inside narration."""
    for index, paragraph in enumerate(body.split('\n\n')):
        actor = 'narrator'
        quoted_actor = None
        if context.startswith('keeper') or (context == 'companion' and not body.startswith('Ione touches')):
            actor = 'ione'
        elif context in ('companion', 'farewell'):
            quoted_actor = 'ione'
        elif context in ('echo', 'altar', 'guardian', 'guardian_choice', 'ending_sever'):
            quoted_actor = 'thessa'
            if context == 'guardian' and index == 0:
                actor = 'thessa'
        elif context == 'camp_letter' and index == 1:
            actor = 'chiron'
        elif context == 'iris_message' and index in (1, 2):
            actor = 'mara'
        elif context == 'prophecy' and index == 0:
            actor = 'oracle'
        if not quoted_actor:
            yield actor, spoken(paragraph)
            continue
        cursor = 0
        for match in re.finditer('“([^”]+)”', paragraph):
            if spoken(paragraph[cursor:match.start()]):
                yield actor, spoken(paragraph[cursor:match.start()])
            yield quoted_actor, spoken(match.group(1))
            cursor = match.end()
        if spoken(paragraph[cursor:]):
            yield actor, spoken(paragraph[cursor:])


def make_plan(script):
    takes, scenes = {}, {}
    for scene in script['scenes']:
        if digest(scene['body']) != scene['key']:
            raise ValueError('Story fingerprint mismatch: ' + scene['context'])
        sequence = []
        for actor, text in pieces(scene['context'], scene['body']):
            if not text or '{hero}' in text:
                raise ValueError('Unresolved spoken address: ' + scene['context'])
            voice, character = CAST[actor]
            beat = next((cue for start, cue in BEATS.items() if text.startswith(start)), None)
            direction = BASE_DIRECTION + character + ' Scene direction: ' + (beat or mood(scene['context'], actor))
            take = dict(actor=actor, voice=voice, text=text, direction=direction, model=MODEL)
            key = digest(json.dumps(take, sort_keys=True, ensure_ascii=False))[:24]
            takes[key] = take
            sequence.append(key)
        scenes[scene['key']] = sequence
    return dict(schema=1, model=MODEL, scenes=scenes, takes=takes)


def export_script(godot):
    WORK.mkdir(parents=True, exist_ok=True)
    subprocess.run([godot, '--headless', '--path', str(ROOT), '--log-file', str(WORK / 'export.log'),
                    '--script', 'res://tools/voice/export_script.gd'], check=True)
    return json.loads((WORK / 'script.json').read_text())


def atomic_json(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    pending = path.with_suffix('.tmp')
    pending.write_text(json.dumps(data, ensure_ascii=False, indent=2) + '\n')
    pending.replace(path)


def credential():
    value = os.environ.get('OPENAI_API_KEY', '')
    if value:
        return value
    # Parse one literal assignment. Never source/execute an env file.
    path = ROOT / '.env.local'
    if path.is_file():
        for line in path.read_text().splitlines():
            if line.startswith('OPENAI_API_KEY='):
                return line.partition('=')[2].strip().strip('\"\'')
    raise RuntimeError('OPENAI_API_KEY is not configured. Use secure local key setup; never commit a key.')


def request_take(take, key):
    payload = dict(model=take['model'], modalities=['text', 'audio'], store=False,
                   audio=dict(voice=take['voice'], format='wav'),
                   messages=[dict(role='system', content=take['direction']),
                             dict(role='user', content='Perform this script exactly:\n' + take['text'])],
                   max_completion_tokens=4096)
    req = urllib.request.Request('https://api.openai.com/v1/chat/completions',
                                 data=json.dumps(payload).encode(),
                                 headers={'Content-Type': 'application/json', 'Authorization': 'Bearer ' + key})
    try:
        with urllib.request.urlopen(req, timeout=180) as response:
            data = json.load(response)
    except urllib.error.HTTPError as error:
        # Never echo request headers or untrusted server bodies into a log.
        raise RuntimeError(f'OpenAI returned HTTP {error.code}; no take was published.') from None
    choice = data['choices'][0]
    audio = choice.get('message', {}).get('audio')
    if choice.get('finish_reason') != 'stop' or not audio:
        raise RuntimeError('Incomplete or missing audio response; no take was published.')
    transcript = audio.get('transcript', '')
    if words(transcript) != words(take['text']):
        raise RuntimeError('Transcript differs from the script; rejected take. Rerun to record a new take.')
    wav = base64.b64decode(audio['data'], validate=True)
    return wav, dict(transcript=transcript, model=data.get('model', take['model']), usage=data.get('usage', {}))


def inspect_wav(data):
    with wave.open(io.BytesIO(data), 'rb') as source:
        rate, channels, width, frames = source.getframerate(), source.getnchannels(), source.getsampwidth(), source.getnframes()
        if width != 2 or channels not in (1, 2) or rate < 16000:
            raise ValueError('Expected 16-bit speech audio at 16 kHz or higher.')
        samples = struct.unpack('<' + 'h' * (frames * channels), source.readframes(frames))
    duration = frames / rate
    rms = math.sqrt(sum(float(x) ** 2 for x in samples) / max(1, len(samples))) / 32768
    clipped = sum(abs(x) >= 32760 for x in samples) / max(1, len(samples))
    if duration < 0.3 or duration > 180 or rms < 0.001 or clipped > 0.01:
        raise ValueError('Rejected silent, clipped, or implausibly long recording.')
    return dict(seconds=round(duration, 3), rms=round(rms, 5), clipped_fraction=round(clipped, 6))


def take_metadata(key):
    meta = WORK / 'takes' / (key + '.json')
    if meta.is_file():
        return json.loads(meta.read_text())
    # A fresh clone can reuse already-reviewed recordings without buying them again.
    credits = ASSETS / 'credits.json'
    if credits.is_file():
        return json.loads(credits.read_text()).get('recordings', {}).get(key, {})
    return {}


def valid_take(key, take):
    path = ASSETS / (key + '.mp3')
    if not path.is_file():
        return False
    data = take_metadata(key)
    return (data.get('take') == take and data.get('file_sha256') == hashlib.sha256(path.read_bytes()).hexdigest()
            and words(data.get('transcript', '')) == words(take['text']))


def master(take, raw, path):
    # A hint of reflected sound in the court. Thin it out as the binding lifts.
    # The last unbound line is as dry and close as a friend speaking beside you.
    filters = ['highpass=f=65', 'afade=t=in:d=0.008']
    actor, text = take['actor'], take['text']
    if actor == 'thessa' and not text.startswith('Tell them'):
        if text.startswith(('I can hear', 'I cannot carry')):
            filters.append('aecho=0.88:0.95:48|105:0.055|0.025')
        else:
            filters.append('aecho=0.78:0.94:62|117|214:0.13|0.06|0.035')
    elif actor == 'oracle':
        filters.append('aecho=0.76:0.94:88|172|253:0.12|0.07|0.035')
    elif actor == 'mara':
        filters.extend(['highpass=f=135', 'lowpass=f=8200', 'aecho=0.9:0.95:32:0.06'])
    filters.extend(['loudnorm=I=-18:TP=-2:LRA=11', 'apad=pad_dur=0.12'])
    with tempfile.TemporaryDirectory(dir=WORK) as folder:
        output = Path(folder) / 'voice.mp3'
        subprocess.run(['ffmpeg', '-hide_banner', '-loglevel', 'error', '-y', '-i', str(raw),
                        '-af', ','.join(filters), '-ar', '24000', '-ac', '1', '-map_metadata', '-1',
                        '-codec:a', 'libmp3lame', '-b:a', '96k', str(output)], check=True)
        cue = performance_data(output, take)
        output.replace(path)
    return cue


def performance_data(path, take):
    """Measure decoded audio so the jaw follows the delivered MP3, including its pauses."""
    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', str(path), '-ar', '24000',
                                   '-ac', '1', '-f', 's16le', '-'])
    samples = array('h', raw)
    if sys.byteorder != 'little':
        samples.byteswap()
    if not samples:
        raise ValueError('Empty MP3 output')
    result = dict(actor=take['actor'], text=take['text'], seconds=round(len(samples) / 24000, 4))
    if take['actor'] == 'ione':
        rms = []
        for i in range(0, len(samples), 480):
            frame = samples[i:i+480]
            rms.append(math.sqrt(sum(x*x for x in frame) / len(frame)))
        peak = max(1, sorted(rms)[int(.96 * len(rms))])
        envelope = bytes(round(255 * min(1, max(0, (v / peak - .035)) ** .7)) for v in rms)
        result['jaw'] = base64.b64encode(envelope).decode('ascii')
    return result


def publish_manifest(plan):
    # Only complete scenes become available in-game. Text-only fallback is explicit.
    complete = {key: ['res://assets/voice/' + take + '.mp3' for take in sequence]
                for key, sequence in plan['scenes'].items()
                if all(valid_take(take, plan['takes'][take]) for take in sequence)}
    recordings = {}
    cues = {}
    for key, take in plan['takes'].items():
        if valid_take(key, take):
            metadata = take_metadata(key)
            cue = metadata.get('cue') or performance_data(ASSETS / (key + '.mp3'), take)
            cues['res://assets/voice/' + key + '.mp3'] = cue
            recordings[key] = dict(take=take, model=metadata['model'], transcript=metadata['transcript'], seconds=metadata['seconds'],
                                   file_sha256=metadata['file_sha256'], cue_sha256=digest(json.dumps(cue, sort_keys=True)))
    atomic_json(ASSETS / 'manifest.json', dict(schema=1, scenes=complete, cues=cues))
    atomic_json(ASSETS / 'credits.json', dict(schema=1, provider='OpenAI', disclosure='AI-generated voices',
                source='Original Saltbound script; original synthetic performances, no voice cloning.',
                recordings=recordings))
    return len(complete)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=['plan', 'record', 'check'])
    parser.add_argument('--godot', default=shutil.which('godot') or '/Applications/Godot.app/Contents/MacOS/Godot')
    parser.add_argument('--limit', type=int, default=1, help='Maximum new takes; default is one audition. No automatic retries.')
    parser.add_argument('--actor', choices=CAST, help='Record only this actor for auditions.')
    args = parser.parse_args()
    if args.limit < 1:
        parser.error('--limit must be positive')
    plan = make_plan(export_script(args.godot))
    atomic_json(WORK / 'plan.json', plan)
    total_words = sum(len(words(take['text'])) for take in plan['takes'].values())
    print(f"{len(plan['scenes'])} scenes · {len(plan['takes'])} unique takes · {total_words} words (~{total_words / 140:.1f} minutes)")
    if args.command == 'plan':
        return
    if args.command == 'check':
        manifest = json.loads((ASSETS / 'manifest.json').read_text()) if (ASSETS / 'manifest.json').exists() else {'scenes': {}}
        expected = {key: ['res://assets/voice/' + take + '.mp3' for take in value] for key, value in plan['scenes'].items()}
        if manifest.get('scenes') != expected:
            raise RuntimeError('Recordings are incomplete or stale; regenerate before claiming a fully voiced release.')
        credits = json.loads((ASSETS / 'credits.json').read_text())['recordings']
        for key, take in plan['takes'].items():
            meta = credits[key]
            if meta['take'] != take or words(meta['transcript']) != words(take['text']):
                raise RuntimeError('Recording provenance does not match current script: ' + key)
            if hashlib.sha256((ASSETS / (key + '.mp3')).read_bytes()).hexdigest() != meta['file_sha256']:
                raise RuntimeError('Recording file changed: ' + key)
            cue = manifest['cues']['res://assets/voice/' + key + '.mp3']
            if (digest(json.dumps(cue, sort_keys=True)) != meta['cue_sha256'] or cue['actor'] != take['actor']
                    or cue['text'] != take['text'] or cue['seconds'] <= 0):
                raise RuntimeError('Stale performance cues: ' + key)
            if take['actor'] == 'ione' and abs(len(base64.b64decode(cue['jaw'])) - 50 * cue['seconds']) > 1:
                raise RuntimeError('Jaw animation duration differs from speech: ' + key)
        print('Every authored scene has verified recordings and matching provenance.')
        return
    ffmpeg = shutil.which('ffmpeg')
    if not ffmpeg:
        raise RuntimeError('ffmpeg is required to normalize and encode recordings.')
    key = credential()
    ASSETS.mkdir(parents=True, exist_ok=True)
    count = 0
    for take_id, take in plan['takes'].items():
        if (args.actor and take['actor'] != args.actor) or valid_take(take_id, take):
            continue
        print(f"Recording {take['actor']}: {take['text'][:72]}", flush=True)
        wav, metadata = request_take(take, key)
        metadata.update(inspect_wav(wav))
        # Keep the original take for listening/review outside the public export.
        raw = WORK / 'takes' / (take_id + '.wav')
        raw.parent.mkdir(parents=True, exist_ok=True)
        raw.write_bytes(wav)
        encoded = ASSETS / (take_id + '.mp3')
        metadata['cue'] = master(take, raw, encoded)
        metadata.update(take=take, file_sha256=hashlib.sha256(encoded.read_bytes()).hexdigest())
        atomic_json(raw.with_suffix('.json'), metadata)
        count += 1
        complete = publish_manifest(plan)
        print(f"Saved {metadata['seconds']:.1f}s · {complete}/{len(plan['scenes'])} scenes complete", flush=True)
        if count >= args.limit:
            break
    print(f"Recorded {count} takes. {publish_manifest(plan)}/{len(plan['scenes'])} scenes ready.")


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error)) from None
