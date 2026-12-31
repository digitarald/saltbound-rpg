#!/usr/bin/env python3
"""Direct, record and validate Saltbound's cast. Standard library + Godot + ffmpeg.

Plan/check never contact a service. Record uses OPENAI_API_KEY only on this machine;
the web game ships ordinary MP3 files and never calls OpenAI.
"""
import argparse
from array import array
from concurrent.futures import ThreadPoolExecutor, as_completed
import base64
import hashlib
import io
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import unicodedata
import urllib.error
import urllib.request
import wave

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT))
from tools.voice import chapters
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
STREET_CAST = {
    'dimos': ('echo', 'A fisherman in his late sixties. A deep salt-roughened murmur, patient, wry, unshowy.'),
    'petra': ('marin', 'A sea captain. Low, sun-worn alto, practical and forthright, calling over one shoulder.'),
    'markos': ('verse', 'Broad, easy midrange warmth, a quick joke from a porter busy hauling crates.'),
    'yanni': ('ash', 'A youthful deckhand. Bright, light and impulsive, words tumbling out before you think.'),
    'irini': ('coral', 'A seasoned market trader. Rich, quick and generous with a laugh just behind the words.'),
    'eleni': ('alloy', 'A worried parent speaking in a low confidential register. Intimate and very clear.'),
    'thea': ('sage', 'A brisk young sailor, open vowels and a soft rasp. You find it hard to admit a feeling.'),
    'stavros': ('ballad', 'An older baker. Weathered, gruff and faintly incredulous. Dry comic timing.'),
    'daphne': ('shimmer', 'An energetic water carrier, bright airy upper register, just a little out of breath.'),
    'nikos': ('cedar', 'A watchful lamplighter. Quiet tenor, earnest and wary. Light clipped phrases.'),
    'kyra': ('sage', 'An elderly council leader. Measured, low and severe. A slight tremor through the dignity.'),
    'leandros': ('ash', 'An old councillor. Formal resonant bass, precise consonants. Fear under the certainty.'),
    'orestis': ('cedar', 'A tired old smith, very low gravel and breath. Long years of guilt, few words.'),
    'lia': ('coral', 'The youngest in the village. A small, high, clear voice, guileless and curious. Natural, no baby talk.'),
}
CAST.update(STREET_CAST)
CAST.update(chapters.CAST)
# The caption and its lookup key always use the authored spelling.
STREET_READINGS = {
    "Ione won't let me put the lighthouse out. Not today.": "Eye-oh-nee won't let me put the lighthouse out. Not today.",
}
STREET_NOTES = {
    'One short. Gods': 'A stunned first breath. Resolve grows in your voice. Say shout clearly, rhyming with out, and land the final T.',
    'Somebody called Thea': 'Trying to keep a straight face as you remember it. Stress me in thanked me. Make the M clear.',
    'Rainbow in the fountain': 'Dry, light and conversational in one register. Pronounce drachmas as DRAHK-muhz, beginning with a clear DR as in drama.',
    'Third link. It went': 'Warm, brisk, almost relieved. Start Third with a clear soft TH as in thin. No long pauses.',
    'Eleni asked me if I sleep': 'A quiet, rueful admission. Keep the voice close and level. Give the last word bit a clear voiced B as in boat.',
    'Forty years of nets': 'Give cut clean its sharp K sounds. Link and I have naturally, with clear consonants.',
    'Her name is Thessa': 'Start with a clear Her. Both times, say Thessa with a soft TH like in thin. You can finally speak her name.',
    'Good chain never': 'Let the word kindness land clearly, both syllables. One clear connected reading.',
    'The step will be': 'Quick dry British understatement. Say step and sweep clearly and finish in the same register.',
    'Hold that plank': 'A clear aspirated H on Hold. Pronounce the name THESS-uh with the TH from thin. She matters to you.',
    'Ione won': 'Speak the opening name as three syllables eye-OH-nee, connected as a single name. Light, low and steady. Pause before the last two words.',
    'She waved first': 'A delighted little smile. Repeat the word first exactly the same both times. Read with a light American accent.',
    'We used to come': 'Speak more quietly on the last sentence, with a wry smile. Keep the original spelling of the names.',
}
STREET_MOOD = {
    'evening': 'An aside to someone passing on the waterfront. Everyday life with unease beneath it.',
    'leaving': 'You have just left home with what you can carry. Hushed but urgent.',
    'hunt': 'You watch the storm from a hillside. Determination through fear.',
    'spared': 'The town is flooded but everyone lives. Tired wonder, a little smile.',
    'severed': 'The pier is dry. Quiet grief in a near murmur, no crying.',
    'alarm': 'A blade flashes near you. One short instinctive shout of alarm.',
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


def matches(take, transcript):
    # Allow an explicit pronunciation spelling only when directed for this
    # particular line. Keep the API's original transcript in the credits.
    actual = words(transcript)
    return actual == words(take['text']) or ('reading' in take and actual == words(take['reading']))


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
    'Thessa. Gods': 'Breathe in before speaking. Carefully pronounce Thessa, with the clear unvoiced TH of thin and stress on THESS. Take a breath, relief surprising you.',
    'Those chains?': 'A confession. Your own family did this. Speak low and close.',
    "I'll get everyone uphill": 'A promise to this one person. Quiet, determined and kind. Exact words only.',
    'I kept them safe.': 'The first time is an accusation through clenched teeth. The second is to yourself, much softer.',
    'Please.': 'Quiet, vulnerable, very clear. Deliver just the line. Plain text, no stage directions.',
    'I can hear the sea': 'The unexpected joy of hearing the water. Let a silence open up before the last three words.',
    'I cannot carry': 'Give a friend permission to let you go. Steady and clear. Nothing left to prove.',
    'My mother said': 'Share something you have not told anyone in years. Ease into a smile.',
    "I'd like to notice": 'Risk asking for something. A soft smile on notice. Say the line smoothly and only once.',
    'I slept through': 'This is a private joke. Still astonished that you were allowed to rest.',
    'First time in nine': 'A half smile on the first word. The relief finally lands.',
    'Across the harbor': 'Recognize a familiar signal. Let that memory warm your voice. Do not count aloud or add words.',
    'Please tell me': 'You see your friend dripping wet. Tease them gently, already checking for injuries.',
    'Wait. Bronze': 'A thought suddenly clicks. Give the name Ione all three syllables, eye-OH-nee. Slow down for the promise.',
    'Beyond the arch': 'Low, clear American English. Give Beyond both syllables distinctly. Use only the supplied words.',
    'The returning tide': 'Quiet American English. Give Ione all three syllables, eye-OH-nee, with gentle emphasis on the last vowel.',
    'Thessa rises': 'Tender American English. Enunciate the opening TH, as in thin, in THESS-uh. Separate She asks for a boat from the line before it.',
    'The sea in your blood': 'Intimate American voice. Enunciate every syllable of Poseidon, poh-SIGH-dun, clearly.',
    'The village memorial': 'American English. Read the names with particular care. Thessa starts with the TH in thin. Nacre sounds like NAY-ker, with the N of night.',
    'The voice breaks': 'Keep your usual American accent. A brief pause between sentences and a little dread on the last words.',
    'The path ends': 'Clear American English, an intimate warning. Articulate each consonant in bronze chains disappear.',
    'The words scrape': 'A shiver of compassion. Very clear American English. Enunciate dragged, with a distinct D.',
    'Morning reaches': 'Gentle American English. Nacre is NAY-ker with a clear initial N. A very tired but peaceful morning.',
    'A voice rises': 'One short sentence, read naturally in American English. Start with A and finish on stone. No introduction.',
    'Ione touches': 'Warm and observant. Ione has three syllables, eye-OH-nee. The recording must begin with Ione and end with lantern.',
    'Ione finds': 'One short sentence. Read Ione as eye-OH-nee and quay as key. Stop after quay, with no other words.',
}


def pieces(context, body):
    """Explicit casting rules distinguish dialogue from quotes inside narration."""
    if chapters.applies(context):
        yield from chapters.pieces(context, body)
        return
    if context.startswith('street/'):
        yield context.split('/')[1], body
        return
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
    takes, scenes, street_takes = {}, {}, []
    for scene in script['scenes']:
        if digest(scene['body']) != scene['key']:
            raise ValueError('Story fingerprint mismatch: ' + scene['context'])
        street = scene['context'].startswith('street/')
        sequence = []
        for actor, text in pieces(scene['context'], scene['body']):
            if not text or '{hero}' in text:
                raise ValueError('Unresolved spoken address: ' + scene['context'])
            voice, character = CAST[actor]
            beat = next((cue for start, cue in BEATS.items() if text.startswith(start)), None)
            direction = BASE_DIRECTION + character + ' Scene direction: ' + (beat or mood(scene['context'], actor))
            if street:
                if actor == 'thessa':
                    character = ('Thessa on her first morning free. An adult daughter of Poseidon. Quiet warmth, '
                                 'surprised laughter and dry wit, breathing easily, unguarded and human.')
                direction = ('Perform just the supplied line verbatim for a fantasy game, in natural conversational English. '
                             'No introduction, additions, stage directions, music or background noise. Dry close microphone. '
                             'Keep moving at conversational speed. Ione sounds like eye-OH-nee, Thessa like THESS-uh. '
                             + character + ' ' + STREET_MOOD[scene['context'].split('/')[2]])
                note = next((v for k,v in STREET_NOTES.items() if text.startswith(k)), None)
                if note:
                    direction += ' ' + note
            take = dict(actor=actor, voice=voice, text=text, direction=direction, model=MODEL)
            if chapters.applies(scene['context']):
                chapters.direct(take, scene['context'], character)
            if street and actor == 'thessa':
                take['unbound'] = True
            if street and text in STREET_READINGS:
                take['reading'] = STREET_READINGS[text]
            key = digest(json.dumps(take, sort_keys=True, ensure_ascii=False))[:24]
            takes[key] = take
            if street:
                street_takes.append(key)
            sequence.append(key)
        scenes[scene['key']] = sequence
    return dict(schema=1, model=MODEL, scenes=scenes, takes=takes, street_takes=street_takes)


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


class TranscriptMismatch(ValueError):
    """This one take needs editorial review. Other lines can still be recorded."""


def request_take(take, key):
    payload = dict(model=take['model'], modalities=['text', 'audio'], store=False,
                   audio=dict(voice=take['voice'], format='wav'),
                   messages=[dict(role='system', content=take['direction']),
                             dict(role='user', content='Perform this script exactly:\n' + take.get('reading', take['text']))],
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
    if not matches(take, transcript):
        rejected = WORK / 'rejected'
        rejected.mkdir(exist_ok=True)
        stem = digest(take['text'])[:12] + '-' + digest(transcript)[:12]
        atomic_json(rejected / (stem + '.json'), dict(requested=take['text'], transcript=transcript))
        (rejected / (stem + '.wav')).write_bytes(base64.b64decode(audio['data'], validate=True))
        raise TranscriptMismatch('Transcript differs from the script. Review the rejected take in .build/voice/rejected.')
    wav = base64.b64decode(audio['data'], validate=True)
    return wav, dict(transcript=transcript, model=data.get('model', take['model']), usage=data.get('usage', {}))


def inspect_wav(data):
    with wave.open(io.BytesIO(data), 'rb') as source:
        rate, channels, width = source.getframerate(), source.getnchannels(), source.getsampwidth()
        if width != 2 or channels not in (1, 2) or rate < 16000:
            raise ValueError('Expected 16-bit speech audio at 16 kHz or higher.')
        # A streamed RIFF may use 0xffffffff for the data size. Never allocate
        # from that sentinel or use it as the length of the performance.
        payload = source.readframes(len(data) // (channels * width))
        if len(payload) % (channels * width):
            raise ValueError('Truncated PCM frame.')
        frames = len(payload) // (channels * width)
        if source.getnframes() not in (frames, 0xffffffff // (channels * width)):
            raise ValueError('Truncated WAV recording.')
        samples = array('h', payload)
        if sys.byteorder != 'little':
            samples.byteswap()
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
            and matches(take, data.get('transcript', '')))


def master(take, raw, path):
    # A hint of reflected sound in the court. Thin it out as the binding lifts.
    # The last unbound line is as dry and close as a friend speaking beside you.
    filters = ['highpass=f=65', 'afade=t=in:d=0.008']
    actor, text = take['actor'], take['text']
    if take.get('mix'):
        # Leave the breaths inside each take. Keep handoffs between speakers tight.
        trim = 'silenceremove=start_periods=1:start_duration=0.012:start_threshold=-57dB:start_silence=0.055'
        filters.extend([trim, 'areverse', trim, 'areverse'])
    if take.get('mix') == 'ridge':
        # A long dramatic rest can hide the next rescue behind a phase
        # change. Tighten only quiet gaps and leave consonants and breaths.
        filters.extend(['silenceremove=stop_periods=-1:stop_duration=0.32:stop_silence=0.18:stop_threshold=-54dB',
                        'atempo=1.08', 'aecho=0.91:0.97:49|103:0.06|0.03'])
    elif actor in ('psamathe', 'watchman', 'chorister'):
        filters.append('aecho=0.92:0.96:35|71:0.07|0.03')
    if actor == 'thessa' and not take.get('unbound') and not text.startswith('Tell them'):
        if text.startswith(('I can hear', 'I cannot carry')):
            filters.append('aecho=0.88:0.95:48|105:0.055|0.025')
        else:
            filters.append('aecho=0.78:0.94:62|117|214:0.13|0.06|0.035')
    elif actor == 'oracle':
        filters.append('aecho=0.76:0.94:88|172|253:0.12|0.07|0.035')
    elif actor == 'mara':
        filters.extend(['highpass=f=135', 'lowpass=f=8200', 'aecho=0.9:0.95:32:0.06'])
    pad = 0.06 if take.get('mix') else 0.12
    filters.extend(['loudnorm=I=-18:TP=-2:LRA=11', f'apad=pad_dur={pad}'])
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


def record_one(take_id, take, key):
    raw = WORK / 'takes' / (take_id + '.wav')
    raw.parent.mkdir(parents=True, exist_ok=True)
    metadata = take_metadata(take_id)
    if raw.is_file() and metadata.get('take') == take and metadata.get('raw_sha256') == hashlib.sha256(raw.read_bytes()).hexdigest():
        wav = raw.read_bytes()
    else:
        print(f"Recording {take['actor']}: {take['text'][:72]}", flush=True)
        wav, metadata = request_take(take, key)
        # Persist the matched response before processing it. A local decoder
        # failure must not require a second paid generation.
        raw.write_bytes(wav)
        metadata.update(take=take, raw_sha256=hashlib.sha256(wav).hexdigest())
        atomic_json(raw.with_suffix('.json'), metadata)
    metadata.update(inspect_wav(wav))
    encoded = ASSETS / (take_id + '.mp3')
    metadata['cue'] = master(take, raw, encoded)
    metadata['file_sha256'] = hashlib.sha256(encoded.read_bytes()).hexdigest()
    atomic_json(raw.with_suffix('.json'), metadata)
    return metadata['seconds']


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('command', choices=['plan', 'record', 'check'])
    parser.add_argument('--godot', default=shutil.which('godot') or '/Applications/Godot.app/Contents/MacOS/Godot')
    parser.add_argument('--limit', type=int, default=1, help='Maximum new takes; default is one audition. No automatic retries.')
    parser.add_argument('--actor', choices=CAST, help='Record only this actor for auditions.')
    parser.add_argument('--auditions', action='store_true', help='Limit the batch to one first take for each actor.')
    parser.add_argument('--village', action='store_true', help='Record only village remarks and startled calls.')
    parser.add_argument('--chapters', action='store_true', help='Record only chapters, Council and epilogues.')
    parser.add_argument('--jobs', type=int, default=1, choices=range(1, 7), help='Concurrent recording requests, default 1.')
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
            raise RuntimeError('Recordings are incomplete or stale for the current cast. Review the plan before publishing.')
        credits = json.loads((ASSETS / 'credits.json').read_text())['recordings']
        if (set(credits) != set(plan['takes']) or {p.stem for p in ASSETS.glob('*.mp3')} != set(credits)
                or set(manifest['cues']) != {path for seq in expected.values() for path in seq}):
            raise RuntimeError('The voice directory, credits and cues must match the recording plan exactly.')
        for key, take in plan['takes'].items():
            meta = credits[key]
            if meta['take'] != take or not matches(take, meta['transcript']):
                raise RuntimeError('Recording provenance does not match current script: ' + key)
            if hashlib.sha256((ASSETS / (key + '.mp3')).read_bytes()).hexdigest() != meta['file_sha256']:
                raise RuntimeError('Recording file changed: ' + key)
            cue = manifest['cues']['res://assets/voice/' + key + '.mp3']
            if (digest(json.dumps(cue, sort_keys=True)) != meta['cue_sha256'] or cue['actor'] != take['actor']
                    or cue['text'] != take['text'] or cue['seconds'] <= 0):
                raise RuntimeError('Stale performance cues: ' + key)
            if take['actor'] == 'ione' and abs(len(base64.b64decode(cue['jaw'])) - 50 * cue['seconds']) > 1:
                raise RuntimeError('Jaw animation duration differs from speech: ' + key)
        print('Every planned performance has a verified recording and matching provenance.')
        return
    ffmpeg = shutil.which('ffmpeg')
    if not ffmpeg:
        raise RuntimeError('ffmpeg is required to normalize and encode recordings.')
    key = credential()
    ASSETS.mkdir(parents=True, exist_ok=True)
    batch = {}
    seen = set()
    for take_id, take in plan['takes'].items():
        actor = take['actor']
        if args.chapters and not take.get('mix'):
            continue
        if args.village and take_id not in plan['street_takes']:
            continue
        if (args.actor and actor != args.actor) or (args.auditions and actor in seen):
            continue
        seen.add(actor)
        if valid_take(take_id, take):
            continue
        batch[take_id] = take
        if len(batch) >= args.limit:
            break
    count = 0
    rejected = []
    with ThreadPoolExecutor(max_workers=args.jobs) as pool:
        pending = {pool.submit(record_one, ident, take, key): ident for ident, take in batch.items()}
        try:
            for job in as_completed(pending):
                try:
                    seconds = job.result()
                except TranscriptMismatch as error:
                    rejected.append(pending[job])
                    print(f"Rejected {pending[job]}: {error}", flush=True)
                    continue
                count += 1
                print(f"Saved {pending[job]} · {seconds:.1f}s · {count}/{len(batch)}", flush=True)
        except BaseException:
            for job in pending:
                job.cancel()
            raise
        finally:
            pool.shutdown(wait=True)
            complete = publish_manifest(plan)
            print(f"{complete}/{len(plan['scenes'])} scenes ready.")
    if rejected:
        raise RuntimeError(f"{len(rejected)} take(s) failed transcript review. No automatic retries.")


if __name__ == '__main__':
    try:
        main()
    except (RuntimeError, ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error)) from None
