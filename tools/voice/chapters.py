"""Direction for playable memories, the harbor floor and the Council."""
from . import conversations


# Reuse the existing palette. A player's appearance or pronouns never set a voice.
CAST = {
    'hero': ('verse', 'A young adult adventurer. Light androgynous mid register, quick and candid. '
             'Let the wit come from having to think on your feet.'),
    'psamathe': ('alloy', 'Psamathe, the sea’s archivist. A crisp, lightly amused contralto. '
                 'Brisk and exact about procedure. A fond, distinctly human impatience.'),
    'watchman': ('echo', 'An old watchman waking up after centuries asleep. Foggy, gravelly and puzzled.'),
    'chorister': ('shimmer', 'An irrepressibly cheerful ghost having fun at a visitor’s expense. Speak, never sing.'),
}
ALIASES = {'her': 'thessa', 'note': 'narrator', 'Voice': 'psamathe', 'Psamathe, Records': 'psamathe',
           'Drowned watchman': 'watchman', 'Drowned chorister': 'chorister'}
SCENES = {
    'net': 'A wall of water is coming. Call over the surf, breathless, fast, make every word count.',
    'bell': 'It is the first safe night in ages. Bright and informal, talking over cake.',
    'chain': 'A goodbye on the last night. The quiet is unbearable. Resist showing how frightened you are.',
    'low': 'A face-to-face conversation on the ocean floor. Find the absurd in the ordinary. Nimble, wry.',
    'question': 'Speak intimately to a new friend. The joke gives way to a serious and vulnerable question.',
    'choice': 'Answer someone looking you in the eye. Direct and compassionate, conversational, never grand.',
    'council': 'By a small fire. Speak closely and plainly. You are finally saying the thing you have been avoiding.',
    'reply': 'A missed connection. Try to be polite as you turn away. A careful breath, hide the sting.',
    'epilogue': 'The morning after. Let the consequence sink in. Gentle, observant, understated with a hint of rueful humor.',
    'ridge': 'Call out with all your strength over a storm. Project clearly, urgently, from the diaphragm. No distortion.',
    'name_call': 'Shout her name with sudden recognition across the waves, the plea of a friend to come back!',
}
BEATS = {
    'legs': 'An enormous relief, undercut with a quick smile. Someone came to help!',
    'name_lost': 'Trying to make sense of a sudden gap in the memory. Troubled, quieter now.',
    'coming': 'Tiny, vulnerable. You have just realized someone might be left behind.',
    'wave': 'Speak softly in awe of a small act of kindness. The storm recedes.',
    'stay': 'Catch yourself hoping. Light, almost afraid to ask.',
    'stay_1': 'A small, sincere promise. No joke here.',
    'oath_0': 'Address a hushed crowd. Deliberate and formal. This is a binding promise.',
    'oath_1': 'Project over the crowd, publicly generous, deliberate, certain.',
    'oath_2': 'Interrupt a solemn oath, matter-of-fact. You mean it.',
    'oath_3': 'With absolute ceremonial weight, swear an oath that cannot be broken. Land the last word cleanly.',
    'thunder': 'Thunder just answered. Suddenly very small.',
    'receipt': 'After the thunder. Deadpan, as though it happens every day.',
    'tongue_0': 'Conspiratorial, hushed urgency. Convince yourself as much as her.',
    'tongue_1': 'In a low voice, uncertain. You know exactly what he means.',
    'tongue_2': 'Cold, hushed finality. An awful decision made to sound practical.',
    'party_0': 'Delighted to see a friend on the way home. Giddy with relief.',
    'party_1': 'Listing your treasures, grinning. You are finally going home.',
    'party_2': 'Surprised and touched to be given a present. No idea what is about to happen.',
    'forgive': 'Almost unable to say it. Look away.',
    'what': 'Still smiling, genuinely puzzled. No suspicion yet.',
    'hold_2': 'A last desperate attempt to stop them. Let the words tumble out.',
    'hold_3c': 'A private plea, reaching across time, put all your hope in this stranger.',
    'stone_1': 'Quiet, clear and unshakeable. Reclaim your name. Let it ring out.',
    'parent': 'Recognize the handwriting. A catch of surprise followed by a little ache.',
    'hurry': 'You are running out of time. Start officious, then lose composure.',
    'hurry_1': 'Drop all pretense of formality. Almost yell the last word.',
    'ride_1': 'Flying at terrific speed. Pure exhilaration!',
    'elders_confess': 'Finally confess in public. Project to the back of the crowd, the first syllables catching.',
    'elders_help': 'A rough attempt at a joke, then sudden resolve.',
    'elders_exile': 'Leaving for good. Barely trust yourself to speak. A small parting kindness.',
}


PICKUPS = {
    "I've got the ocean": "Make 'quickly' very clear. A plea for help disguised as politeness.",
    'Ione! There are': 'Call to your friend eye-OH-nee, three clear syllables. You cannot believe what you just saw.',
    "I'm fine, Ione!": "Clearly insist you're fine to your friend eye-OH-nee. No one believes you.",
    'Through it': "Enunciate the TH sound in 'through'. A lifeguard giving urgent, precise instructions.",
    'One more. Little one': "Break the bad news with restrained urgency. Clearly emphasize the net.",
    "They're starting.": "A quick confidential aside. Stress the T in starting.",
    'Was that for us': 'A startled question after a thunderclap. Give the first word as much weight as the last.',
    'I hold the tide': 'Count the tides, finish the job. Slow slightly on the first part of the second sentence.',
    "They're going to swear": 'Make this a secret. Stress both words in the last sentence, especially THE.',
    'Her eyes are': 'Notice her eyes for the first time. Warm and precise, emphasize the word deep.',
    'She kept every promise': 'Very clearly defending your friend to the other elders, slower on the last three words.',
    'You came to see me off': 'Delighted recognition. A moment, then a sheepish confession. Give each word its space.',
    'Orestis, did you': 'Greet your friend, oh-RES-tis. You are touched by his kindness.',
    "They can't see you": "Dry and clear. Give the B in barely weight. Last sentence is an abrupt change of heart.",
    'By which I mean': 'A sudden pivot to plain English. Enunciate each word clearly, especially the first four.',
    'Thessa!': 'Call out to a friend across the pier, with desperate hope. Clear TH sound. No scream.',
    'Ione was very': 'A witheringly dry put-down. The name has three syllables: eye - OH - nee.',
    'Nearly the whole village shouted': 'Light humor, then a secret smile on the last sentence. Give days and Ione separate space. Say eye-OH-nee.',
    'Orestis has a hammer': 'Gentle observation. Clear consonants on the last clause.',
    'Behind you, thirteen': 'With a smile at the absurdity. Enunciate each word of the second sentence.',
    'Leandros turns': 'One smooth, connected thought. Leandros is lee-AN-dross. Cleanly land the last word.',
    'I have been not looking': 'Exhaustion, the weight of nine tides of guilt. Clearly articulate tides.',
    'And the one after': 'Your terrible realization spills out. Stress the word Nacre, pronounced NAY-ker.',
    'She liked honey': 'A simple, wistful memory, one flowing sentence at an everyday pace. Finish clearly on cake.',
    'Leandros says. It': 'Say lee-AN-dross. A short, fluid aside rather than three separate thoughts.',
    'Fifteen!': 'Shout a rescue count over a storm, fast and fierce. Thessa is the missing person. You refuse to lose her.',
    "Thessa! It's Thea!": 'Shout this urgently across a windy headland. Gratitude tumbling out. Say THEE-uh.',
    'THESSA! HELLO!': 'Project from a hillside in one exuberant breath, frantically waving both arms.',
    "I CAN'T SWIM": 'Bellow over the wind, fast and defiant. Turn the admission into a heartfelt plea for her life.',
    'THE THIRD LINK': 'A smith finally using his full voice, holler urgent instructions over crashing surf. Fast and clear.',
    'PULL, Leandros!': 'Project sharply as you haul together in a storm. A barked command with wry exasperation.',
}


def applies(context):
    return context.split('/')[0] in SCENES or context.startswith('chapter/')


def pieces(context, body):
    kind, *parts = context.split('/')
    if kind in ('question', 'council'):
        yield from conversations.pieces(context, body)
    elif kind == 'chapter':
        role = parts[-1]
        yield ALIASES.get(role, role.lower()), body
    elif kind in ('name_call', 'choice'):
        yield 'hero', body.strip('“”')
    elif kind == 'epilogue':
        yield 'narrator', body
    else:
        yield parts[-1], body


def direct(take, context, character):
    kind, *parts = context.split('/')
    scene = parts[0] if kind == 'chapter' else kind
    beat = parts[1] if kind == 'chapter' else parts[-1] if parts else ''
    actor = take['actor']
    if actor == 'thessa' and beat != 'stone_1':
        character = ('Thessa, a young adult daughter of the sea. Athletic, warm, a little husky. '
                     'A nimble wit and generosity even under pressure.')
        take['unbound'] = True
    note = BEATS.get(beat, SCENES[scene]) if kind == 'chapter' or context.startswith('council/answer/') else SCENES[scene]
    if actor == 'narrator' and scene != 'epilogue':
        note = ('A very quick, light connecting aside. Flow straight into the next sentence.' if len(take['text']) < 26
                else 'Quiet, personal, conversational storytelling. Stay close to the action, let the listener picture it.')
    if context.startswith('council/demand/') and take['text'].startswith('What would'):
        note = 'One intimate, clear question, with a sinking feeling. No sigh before the words.'
    if take['text'].startswith(("I'm fine, Ione!", 'Ione was very', 'Nearly the whole village shouted')):
        take['reading'] = take['text'].replace('Ione', 'Eye-oh-nee')
    if context == 'question/low' and actor == 'psamathe':
        note = 'Read the ancient register aloud with crisp legal precision. This makes the evidence official.'
    note = next((value for start, value in PICKUPS.items() if take['text'].startswith(start)), note)
    take['direction'] = (
        'Perform only the supplied words verbatim for a fantasy game. Natural spoken English, dry close microphone. '
        'No preamble, additional words, music, effects or background. Keep the pace conversational, no long pauses. '
        'Ione sounds like eye-OH-nee, Thessa THESS-uh, Nacre NAY-ker, Psamathe SAM-uh-thee, '
        'Kyra KYE-ruh, Leandros lee-AN-dross, Orestis oh-RES-tis, Styx sticks. '
        + character + ' ' + note)
    take['mix'] = 'ridge' if kind == 'ridge' else 'dialogue'
    if kind == 'ridge':
        take['direction'] = (
            'Perform only this exact English line for a game. No preamble or sound effects. Clean close microphone. '
            'Briskly project the exact line verbatim over the wind to a friend. '
            'Speak each word clearly at a lively pace. Thessa sounds like THESS-uh. '
            + character + ' ' + note)
        if actor == 'dimos':
            take['direction'] = ('Perform only the supplied words verbatim as a rugged old fisherman. '
                                 'An old man, deep gravelly baritone. Speak in a low register, warm and urgent. '
                                 'A private confession. No other sounds. Brisk, natural and very clear.')
            take['reading'] = "I can't swim, girl! Never could! You went back for me! Now come back for you!"
        if actor == 'orestis':
            take['reading'] = 'The third link, Thessa! Pull on the third! It was never any good! I made sure!'
            take['direction'] += ' Stress the hard K on link. He is telling her how to break a chain.'
        if actor == 'yanni':
            take['reading'] = "Thessa! Hello! You don't know me! You're doing really well!"
            take['direction'] += ' Cheer her on, young and joyful. Land the last word clearly. Well rhymes with bell.'
        if actor == 'kyra':
            take['direction'] += ' Say pull as in tug, rhymes with full. Leandros is lee-AN-dross.'
    if take['text'] in ('She licks her thumb.', 'says Dimos.', 'Kyra says.', 'she says.', 'Leandros says.'):
        take['direction'] = ('Read the entire short sentence of narration verbatim in English. '
                             'This is the complete audiobook excerpt. No other words. ' + character +
                             (' The guest has just eaten honey cake.' if take['text'].startswith('She licks')
                              else ' This is an attribution between two lines of dialogue. Keep it brief and natural.'))
        if 'Kyra' in take['text']: take['direction'] += ' Kyra is KYE-ruh.'
        if 'Leandros' in take['text']: take['direction'] += ' Leandros is lee-AN-dross.'
