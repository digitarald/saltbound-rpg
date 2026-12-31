"""Who lives in Nacre and what they wear. Colours, posts and lines belong to
content/villagers.gd; this file only shapes meshes. Zones are listed in villagers.py."""
CLOTH_A, CLOTH_B, LEATHER, LINEN = 1, 2, 4, 11
CAST = {
    # Harbor
    'dimos':  dict(body=0, face=dict(nose=.9, hump=.8, droop=.6, bone=.7, chin=.4), hair=0, beard=.8, hat=True, hem=.62, flare=.10, folds=8, sleeve=.46, hose=CLOTH_B, boots=.30, sash=LEATHER, girth=.018, props=['net']),
    'petra':  dict(body=1, face=dict(jaw=.6, bone=.9, hump=.5, brow=.4), hair=0, scarf=CLOTH_B, hem=.58, flare=.12, folds=8, sleeve=.44, hose=LINEN, boots=.34, sash=LEATHER, props=['rope']),
    'markos': dict(body=0, face=dict(wide_nose=.9, lips=.8, jaw=.7, brow=.5), hair=3, hem=.60, flare=.12, neck=.10, sleeve=.16, sleeve_wide=.016, hose=LINEN, boots=.16, sash=CLOTH_B, props=['crate']),
    'yanni':  dict(body=0, face=dict(nose=.3, chin=.6, cheek=-.5, long=.6), hair=0, beard=.18, hem=.55, flare=.13, sleeve=.62, hose=CLOTH_B, boots=.30, sash=LEATHER),
    # Market and lanes
    'irini':  dict(body=1, face=dict(cheek=.9, wide_nose=.4, chin=-.3, lips=.4), hair=1, scarf=LINEN, hem=.20, flare=.20, folds=10, girth=.022, sleeve=.52, sleeve_wide=.026, apron='bib', props=['cloth']),
    'thea':   dict(body=1, face=dict(nose=.4, bone=.6, long=.4), hair=2, hem=.13, flare=.22, folds=11, deep=.13, sleeve=.66, sleeve_wide=.045, trim=CLOTH_B, sash=CLOTH_B, shawl=CLOTH_B, props=['basket']),
    'stavros':dict(body=0, face=dict(droop=.9, cheek=.6, wide_nose=.6, jaw=.3), hair=3, beard=.35, hem=.45, flare=.13, girth=.040, sleeve=.50, hose=LINEN, boots=.14, apron='waist', props=['broom']),
    'daphne': dict(body=1, face=dict(nose=-.5, lips=.7, cheek=.3), hair=1, hem=.30, flare=.24, folds=12, sleeve=.20, sleeve_wide=.03, sash=LINEN, trim=LINEN, props=['amphora']),
    'nikos':  dict(body=0, face=dict(chin=.5, hump=.5, bone=.4), hair=0, beard=.2, hem=.50, flare=.14, sleeve=.94, sleeve_wide=.012, hose=CLOTH_B, boots=.14, sash=CLOTH_B, props=['lantern']),
    # The council, and the man who made the chains
    'kyra':   dict(body=1, face=dict(droop=.8, bone=.9, cheek=-.6, chin=.5, hump=.5), hair=0, scarf=CLOTH_B, hem=.10, flare=.18, folds=12, deep=.14, sleeve=.90, sleeve_wide=.04, wrap=CLOTH_B, belt=None, props=['staff']),
    'leandros':dict(body=0, face=dict(nose=.7, droop=.7, brow=.8, bone=.6, long=.7), hair=3, beard=1.0, hem=.12, flare=.15, folds=12, deep=.13, sleeve=.60, sleeve_wide=.05, wrap=CLOTH_B, belt=None),
    'orestis':dict(body=0, face=dict(jaw=1., brow=.9, wide_nose=.6, hump=.6), hair=None, beard=.6, hem=.56, flare=.10, girth=.020, sleeve=.20, sleeve_wide=.014, hose=CLOTH_B, boots=.34, apron='bib', apron_zone=LEATHER, sash=LEATHER, props=['stool']),
    # The girl from the tide
    'lia':    dict(body=1, face=dict(cheek=1., nose=-.9, jaw=-.5, chin=-.7, bone=-.6), head=1.26, hair=2, hem=.36, flare=.26, folds=9, sleeve=.80, sleeve_wide=.018, boots=.14, sash=CLOTH_B, trim=CLOTH_B, mittens=True),
    # A daughter of Poseidon, before the stone. The sash was a camp shirt once.
    'thessa': dict(body=1, face=dict(jaw=.35, bone=.7, brow=.45, nose=.2, lips=.4), hair=1, locks=True, hem=.13, flare=.24, folds=12, deep=.15, sleeve=.14, sleeve_wide=.028, trim=LINEN, sash=CLOTH_B, beads=True),
    # Anyone, when the village has to leave
    'eleni':  dict(body=1, face=dict(long=.5, lips=.3, brow=.2), hair=0, hem=.22, flare=.20, folds=10, sleeve=.88, sleeve_wide=.02, sash=LEATHER, shawl=LINEN, props=['bundle']),
}
