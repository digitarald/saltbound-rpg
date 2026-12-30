"""Casting and transcript regressions. No network, provider credentials or charges."""
import importlib.util
from pathlib import Path
import unittest
import tempfile
from unittest.mock import patch
import zipfile

SPEC = importlib.util.spec_from_file_location('record_voice', Path(__file__).resolve().parents[1] / 'tools/voice/record.py')
voice = importlib.util.module_from_spec(SPEC)
SPEC.loader.exec_module(voice)


class VoicePipelineTests(unittest.TestCase):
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
