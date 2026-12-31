"""Casting and transcript regressions. No network, provider credentials or charges."""
import importlib.util
import io
import wave
from pathlib import Path
import unittest
import tempfile
from unittest.mock import patch
import zipfile

SPEC = importlib.util.spec_from_file_location('record_voice', Path(__file__).resolve().parents[1] / 'tools/voice/record.py')
voice = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(voice)


class VoicePipelineTests(unittest.TestCase):
    def test_thessa_street_direction_never_changes_guardian_takes(self):
        def scene(context, line):
            return dict(key=voice.digest(line), context=context, body=line)
        court = scene('guardian', 'I kept them safe.')
        street = scene('street/thessa/spared', "I've been given a mitten. On loan. There are terms.")
        plan = voice.make_plan({'scenes':[court, street]})
        [bound] = plan['scenes'][court['key']]
        [free] = plan['scenes'][street['key']]
        self.assertEqual(plan['street_takes'], [free])
        self.assertEqual(plan['takes'][free]['voice'], plan['takes'][bound]['voice'])
        self.assertEqual(plan['takes'][free]['actor'], 'thessa')
        self.assertTrue(plan['takes'][free]['unbound'])
        self.assertNotIn('unbound', plan['takes'][bound])

    def test_street_pronunciation_preserves_script_and_key(self):
        line = "Ione won't let me put the lighthouse out. Not today."
        key = voice.digest(line)
        plan = voice.make_plan({'scenes':[dict(key=key, context='street/nikos/leaving', body=line)]})
        take = plan['takes'][plan['scenes'][key][0]]
        self.assertEqual(take['actor'], 'nikos')
        self.assertEqual(take['text'], line)
        self.assertTrue(take['reading'].startswith('Eye-oh-nee '))
        self.assertTrue(voice.matches(take, line))
        self.assertTrue(voice.matches(take, take['reading']))
        self.assertFalse(voice.matches(take, take['reading'] + ' Extra.'))
        self.assertFalse(voice.matches({'text':line}, take['reading']))

    def test_chapter_directions_do_not_cross_between_scenes(self):
        def direct(context, text):
            key = voice.digest(text)
            plan = voice.make_plan({'scenes':[dict(key=key, context=context, body=text)]})
            return list(plan['takes'].values())
        [guest] = direct('chapter/bell/receipt/her', "That's your receipt.")
        [bound] = direct('chapter/chain/stone_1/Thessa', 'My name is Thessa.')
        self.assertEqual(guest['voice'], bound['voice'])
        self.assertTrue(guest['unbound'])
        self.assertNotIn('unbound', bound)
        self.assertIn('thunder', guest['direction'])
        [hero] = direct('choice', '“I was there.”')
        self.assertEqual((hero['actor'],hero['text']), ('hero','I was there.'))
        [call] = direct('ridge/kyra', 'PULL, Leandros! With your LEGS!')
        self.assertEqual(call['voice'], voice.STREET_CAST['kyra'][0])
        self.assertEqual(call['mix'], 'ridge')

    def test_streamed_wav_duration_uses_actual_pcm(self):
        buffer = io.BytesIO()
        with wave.open(buffer, 'wb') as wav:
            wav.setparams((1, 2, 24000, 0, 'NONE', ''))
            wav.writeframes(b'\x00\x08' * 12000)
        raw = bytearray(buffer.getvalue())
        expected = voice.inspect_wav(raw)
        self.assertEqual(expected['seconds'], .5)
        with self.assertRaisesRegex(ValueError, 'Truncated'):
            voice.inspect_wav(raw[:-2])
        raw[4:8] = raw[40:44] = b'\xff' * 4
        self.assertEqual(voice.inspect_wav(raw), expected)

    def test_failed_master_recovers_without_regeneration(self):
        take = dict(actor='ione', text='Stay.')
        with tempfile.TemporaryDirectory() as tmp, patch.object(voice, 'WORK', Path(tmp)), patch.object(voice, 'ASSETS', Path(tmp)):
            def encode(take, raw, output):
                output.write_bytes(b'encoded fixture')
                return {'seconds':1}
            with patch.object(voice, 'request_take', return_value=(b'fixture', {'transcript':'Stay.'})) as generate, \
                 patch.object(voice, 'inspect_wav', return_value={'seconds':1}):
                with patch.object(voice, 'master', side_effect=ValueError('bad encoder')), self.assertRaises(ValueError):
                    voice.record_one('fixture', take, 'unused')
                with patch.object(voice, 'master', side_effect=encode):
                    voice.record_one('fixture', take, 'unused')
                generate.assert_called_once()
                self.assertTrue(voice.valid_take('fixture', take))

    def test_mentor_quote_does_not_capture_quote_in_narration(self):
        parts = list(voice.pieces('camp_letter', 'The letter.\n\n“Come home.”\n\nNot “another Percy Jackson.”'))
        self.assertEqual([p[0] for p in parts], ['narrator', 'chiron', 'narrator'])

    def test_mixed_dialogue_has_correct_speakers_in_order(self):
        parts = list(voice.pieces('farewell', 'Ione arrives. “Hello.” They smile. “Stay.”'))
        self.assertEqual(parts, [('narrator', 'Ione arrives.'), ('ione', 'Hello.'), ('narrator', 'They smile.'), ('ione', 'Stay.')])

    def test_guardian_repetition_is_performed(self):
        parts = list(voice.pieces('guardian', 'I kept them safe. I kept them safe.\n\nA human voice.\n\n“Please.”'))
        self.assertEqual([p[0] for p in parts], ['thessa', 'narrator', 'thessa'])

    def test_addresses_use_authored_neutral_adaptation(self):
        self.assertEqual(voice.spoken("You're {hero}? Ione."), 'Ione.')
        self.assertEqual(voice.spoken('And {hero}? Come back.'), 'And listen. Come back.')
        self.assertEqual(voice.spoken("{hero}'s story is not finished."), 'Your story is not finished.')

    def test_transcript_accepts_typography_but_not_extra_or_missing_words(self):
        self.assertEqual(voice.words('“Don’t go—please.”'), voice.words("Don't go, please!"))
        self.assertNotEqual(voice.words('Please. Please.'), voice.words('Please.'))
        self.assertNotEqual(voice.words('I kept them safe.'), voice.words('Of course. I kept them safe.'))

    def test_direction_and_text_invalidate_cached_take(self):
        def plan(text):
            return voice.make_plan({'scenes':[dict(key=voice.digest(text), context='arrival', body=text)]})
        self.assertEqual(plan('Hello.'), plan('Hello.'))
        self.assertNotEqual(set(plan('Hello.')['takes']), set(plan('Hello again.')['takes']))

    def test_fingerprints_reject_stale_story_export(self):
        with self.assertRaises(ValueError):
            voice.make_plan({'scenes':[dict(key='old', context='arrival', body='Revised.')]})

    def test_unresolved_names_are_never_recorded(self):
        text = 'Hello {hero}.'
        with self.assertRaises(ValueError):
            voice.make_plan({'scenes':[dict(key=voice.digest(text), context='arrival', body=text)]})

    def test_source_archive_excludes_local_credentials(self):
        spec = importlib.util.spec_from_file_location('web_workflow', voice.ROOT / 'tools/web.py')
        web = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(web)
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            (root / '.env.local').write_text('NON_SECRET_TEST_FIXTURE=excluded')
            (root / 'project.godot').write_text('config_version=5')
            with patch.object(web, 'ROOT', root), patch.object(web, 'BUILD', root / '.build'):
                web.source_archive()
                with zipfile.ZipFile(web.BUILD / 'Saltbound-source-web.zip') as archive:
                    self.assertIn('saltbound/project.godot', archive.namelist())
                    self.assertFalse(any('.env' in name for name in archive.namelist()))


if __name__ == '__main__':
    unittest.main()
