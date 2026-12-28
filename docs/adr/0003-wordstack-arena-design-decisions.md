# WordStack Arena: Client-Simulated Wells, Bare Anchors, and Offline Power Block Choices

For **WordStack Arena** (`id: "wordstack"`), we chose three interlocking trade-offs: (1) each **Player** simulates smooth 60fps falling blocks locally inside one personal well surrounded by read-only **Rival Mini-Wells** (auto-targeting the highest-score alive rival in 2–4 player matches), synchronizing only discrete events (`ws_match`, `ws_miss`, `ws_landed`, `ws_ko`, `ws_ai_sync`) over **MatchSession**; (2) falling **Collocations** blocks display only the bare anchor (e.g., `___ up`, `___ cold`) and accept *every* collocation sharing that anchor plus `alt_answers`, requiring the **Smart Word Bank** to exclude alternate valid partners from its distractors; and (3) **Word Forge** **Power Blocks** use no typing and instead draw from an offline-authored `choices` array in `word_formation.json` (with `A2` sessions drawing **Anagram** **Power Blocks** from `words.json` only).

## Considered Options

- **Shared center falling lane:** Rejected because faster players or lower-ping devices snipe every block, leaving others idle and breaking the personal **Smart Word Bank** fantasy.
- **Type-based Word Forge Power Blocks:** Rejected because popping up an OS virtual keyboard on mobile covers half the well during a real-time falling-block match.
- **Runtime morphological distractor synthesis for Word Forge:** Rejected because suffix/prefix string mangling risks generating accidental real words or awkward non-words without review.
- **Anchor + Partnership Type badge on falling blocks:** Considered to disambiguate the 18 shared anchors (e.g., `___ cold` -> `bitter` vs `bitterly`), but rejected in favor of bare anchors accepting all matching partners to keep mid-drop scanning faster and more playful.
- **Tap-to-target rivals in 3–4P matches:** Rejected because switching focus from the 6-word bank to mini-wells mid-drop creates mobile mis-taps; auto-targeting the leader balances family matches automatically.

## Consequences

- `word_formation.json` gains an offline-authored `choices` field (3 distractors per entry, reviewed for obvious errors) before shipping **WordStack Arena**.
- **WordStack Arena** stays excluded from **Family Medley** and uses `MatchSession`'s existing `send_game_action` / `_broadcast_game_event` seam (plus an `end_round` flag for early KO resolution).
- Every **Smart Word Bank** refill enforces the **exactly 1 valid partner** invariant for shared bare anchors (replacing any extra valid partner with a non-matching distractor) and must be covered by a unit test.
- Playtest-validated baseline pacing: `5.0s` drop (`6.5s` Chill / `4.0s` Turbo / `3.5s` Survival floor), `1.5s` lockout, **Power Block** every `6` blocks, `0.50×` Slow-Mo.
- Naming deliberately avoids "Duel" everywhere in UI, IDs, and docs because rooms support 2–4 **Players**.
