"""Offline checks for acting, attribution and the receipt's paragraph breaks."""
from pathlib import Path
import re
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools/voice'))
from conversations import pieces


class ConversationTests(unittest.TestCase):
    def test_fear_has_an_echo_between_two_different_people(self):
        body = ('“The tenth tide,” Kyra says at last. “And the one after.”\n\n'
                '“We could have moved the houses,” Leandros says.\n\n'
                '“We could have moved the houses,” says Kyra, and puts her hand over her eyes. '
                '“What would you have us do?”')
        turns = list(pieces('council/demand/fear', body))
        self.assertEqual([actor for actor, text in turns if text.startswith('We could')],
                         ['leandros', 'kyra'])
        self.assertEqual(re.findall(r"\w+", ' '.join(line for _, line in turns)), re.findall(r"\w+", body))

    def test_speaking_to_either_elder_gives_the_same_scene(self):
        body = '“If you have come to shout,” Kyra says, “Ione was very thorough.”\n\n“We did it for Nacre.”'
        for actor in ('kyra', 'leandros'):
            turns = list(pieces('council/ask/' + actor, body))
            self.assertEqual([who for who, _ in turns], ['kyra', 'narrator', 'kyra', 'leandros'])

    def test_hero_answers_leandros_but_does_not_read_stage_directions(self):
        for opening in ['receipt', 'witness']:
            body = '“I told you.”\n\n“The sea can read,” you tell him.\n\n“Paid in full,” she says. “I wrote that.” “What now?”'
            turns = list(pieces('council/demand/' + opening, body))
            self.assertEqual(turns[:3], [('leandros', 'I told you.'), ('hero', 'The sea can read.'),
                                         ('narrator', 'you tell him.')])
            self.assertEqual(turns[-1], ('kyra', 'What now?'))

    def test_thessa_and_the_storyteller_share_the_cake_scene(self):
        body = '“They want nine nights,” she says. “Then I get the boat.”\n\nShe licks her thumb. “They swear.” “Do you trust them?”'
        turns = list(pieces('question/bell', body))
        self.assertEqual([who for who, _ in turns], ['thessa', 'narrator', 'thessa', 'narrator', 'thessa', 'thessa'])

    def test_receipt_is_read_and_stamped_by_records(self):
        paragraphs = ['The stone is black.', 'RECEIVED OF THESSA.\nOWED TO HER: THE DOOR.',
                      'PAID IN FULL.', 'Two names.']
        turns = list(pieces('question/low', '\n\n'.join(paragraphs)))
        self.assertEqual(turns, list(zip(['narrator', 'psamathe', 'psamathe', 'narrator'], paragraphs)))

    def test_reject_changed_structure_before_the_first_take(self):
        for context, body in [('council/answer/elders_help', '“Missing a quote.”'),
                              ('council/ask/thea', '“One.” “Two.”'),
                              ('council/ask/thea', '“One.” “Two.'),
                              ('question/low', 'A ledger.\n\nPAID IN FULL.')]:
            with self.subTest(context=context, body=body), self.assertRaises(ValueError):
                next(pieces(context, body))


if __name__ == '__main__':
    unittest.main()
