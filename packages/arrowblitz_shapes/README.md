# ArrowBlitz shape pack 5

Use `await ShapePack.load()` in the Flutter host. Read a one-based level from 1 through 300 and create a `ShapeController`. The Flame renderer and the standalone ShapeBoard share the same fit and background. Generated Rapid rounds keep their normal fit.

The schema-1 document in `assets/levels.json` uses a row-major mask, with zero for background and 1–4 for playable tones. Each arrow lists cell indices from tail to head. The final two cells determine its direction. The guide lists zero-based arrow IDs in one legal order. The first still-active legal entry gives the next hint. All four directions are represented on each board.

Only v5 snapshots are compatible. Preserve unlocked IDs from the previous 300-level editions. See the enclosing project's VERIFICATION.md for independent verifier commands and Flutter tests.
