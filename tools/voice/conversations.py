"""Cast interleaved voices from the chapter and Council dialogue boxes.

Text and paragraph breaks stay in Godot. These are the speakers of the quoted
turns, in order. A narrator reads every intervening beat, even the short tags.
"""
import re


ELDERS = ('kyra', 'kyra', 'leandros')
QUOTES = {
    'question/bell': ('thessa',) * 4,
    'council/ask/kyra': ELDERS,
    'council/ask/leandros': ELDERS,
    'council/ask/elders': ELDERS,
    'council/ask/petra': ('petra', 'petra'),
    'council/ask/thea': ('thea',),
    'council/ask/yanni': ('yanni', 'yanni'),
    'council/ask/dimos': ('dimos',) * 3,
    'council/ask/orestis': ('orestis',),
    'council/ask/lia': ('lia', 'lia'),
    'council/demand/receipt': ('leandros', 'hero', 'kyra', 'kyra', 'kyra'),
    'council/demand/witness': ('leandros', 'hero', 'kyra', 'kyra', 'kyra'),
    'council/demand/fear': ('kyra', 'kyra', 'leandros', 'kyra', 'kyra'),
    'council/answer/elders_confess': ('kyra', 'kyra'),
    'council/answer/elders_help': ('leandros', 'leandros'),
    'council/answer/elders_exile': ('kyra', 'kyra'),
}


def pieces(context, body):
    """Yield (actor, text), rejecting structural changes before recording."""
    paragraphs = body.split('\n\n')
    if context == 'question/low':
        # Psamathe reads the actual entries from the register. Keep the stamp
        # separate so that the subtitle highlight follows the seal.
        if len(paragraphs) != 4 or not paragraphs[1].startswith('RECEIVED ') or paragraphs[2] != 'PAID IN FULL.':
            raise ValueError('Review the casting of the Stygian receipt')
        yield from zip(('narrator', 'psamathe', 'psamathe', 'narrator'), paragraphs)
        return

    actors = QUOTES[context]
    turns = []
    spoken = 0
    for paragraph in paragraphs:
        for i, chunk in enumerate(re.split(r'“([^“”]+)”', paragraph)):
            text = chunk.strip()
            if not text:
                continue
            if '“' in text or '”' in text or (i % 2 and spoken >= len(actors)):
                raise ValueError('Review dialogue quotes in ' + context)
            actor = 'narrator'
            if i % 2:
                actor = actors[spoken]
                spoken += 1
            # Tags like “says Dimos,” are complete takes in the recording
            # booth. Give them a clean finish without changing any words.
            if text.endswith((',', ':')):
                text = text[:-1] + '.'
            turns.append((actor, text))
    if spoken != len(actors):
        raise ValueError('Review dialogue casting in ' + context)
    yield from turns
