# Sound handoff

The work for the three memories, the Low Road, the hunt, the two mornings and the street cast has moved into [The sound of Nacre](SOUND.md). See [voice production](VOICE_ACTING.md) for the cast and [web verification](WEB_VERIFICATION.md) for test coverage.

## Boundaries for future changes

- All four chapters, Council exchanges, six calls from the ridge, branching epilogues and 115 street lines have recordings. For changes to the chapters, Council, ridge calls or epilogues, follow the [recording guide](VOICE_ACTING.md) and use `record --chapters`. Keep the calls audible over the wordless crowd and preserve Lia’s silent gesture.
- Keep warnings aligned to the attack or chapter clock. Damage, animation and ground markings rely on that clock. Every attack must stay readable with sound off.
- Run `python3 tools/web.py test --full` and `python3 tools/web.py build` before publishing. Listen on a clean browser load, at both sides of a skip, during the flooded fight and through the last spoken line of both endings.
- Hardware listening and end-to-end latency on Safari remain open. A capture of the browser mix cannot measure the listener’s device or room.
