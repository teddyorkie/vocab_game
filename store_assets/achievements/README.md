# Google Play Games Services — Achievement Icons & Metadata

All 8 icons below are **512 × 512**, **32-bit RGBA PNG**, and under **1 MB** (`355 KB`–`451 KB`), matching `config/gpgs_ids.json` and `Platform.BADGE_NAMES`.

## Achievement Table (Copy into Google Play Console)

| Order | Badge Key | Play Console ID | Display Name | Description (Play Console) | Type | Steps | Points (XP) | Icon File |
|---|---|---|---|---|---|---|---|---|
| 1 | `first_win` | `CgkI19Kc5tACEAIQAQ` | **First Word!** | Solve your very first English vocabulary anagram in a game session. | Standard | — | **10** (1,000 XP) | `01_first_win.png` |
| 2 | `a1_a2_starter` | `CgkI19Kc5tACEAIQBQ` | **Rising Explorer** | Solve an A1 or A2 beginner-level vocabulary word and finish the session. | Standard | — | **15** (1,500 XP) | `02_a1_a2_starter.png` |
| 3 | `streak_5` | `CgkI19Kc5tACEAIQAw` | **5-Streak Fire** | Solve 5 vocabulary words in a row without missing a turn in one session. | Standard | — | **25** (2,500 XP) | `03_streak_5.png` |
| 4 | `boss_slayer` | `CgkI19Kc5tACEAIQBA` | **Boss Slayer** | Conquer a Bonus Boss Round featuring 2 extra distractor letter tiles. | Standard | — | **30** (3,000 XP) | `04_boss_slayer.png` |
| 5 | `perfect_run` | `CgkI19Kc5tACEAIQAg` | **Perfect Session** | Solve every single word in a session of at least 5 words with 100% accuracy. | Standard | — | **40** (4,000 XP) | `05_perfect_run.png` |
| 6 | `advanced_scholar` | `CgkI19Kc5tACEAIQBg` | **Word Scholar** | Solve an advanced C1 or C2 vocabulary word and complete the session. | Standard | — | **50** (5,000 XP) | `06_advanced_scholar.png` |
| 7 | `word_collector_15` | `CgkI19Kc5tACEAIQBw` | **15 Words Mastered** | Master 15 unique English words across your learning sessions. | **Incremental** | **15** | **30** (3,000 XP) | `07_word_collector_15.png` |
| 8 | `word_collector_50` | `CgkI19Kc5tACEAIQCA` | **50 Words Mastered** | Master 50 unique English words to build a powerhouse vocabulary. | **Incremental** | **50** | **60** (6,000 XP) | `08_word_collector_50.png` |

- **Initial State:** Revealed (all 8)
- **Total Points:** **260** points (**26,000** Play Games XP) — multiples of 5 (`10`–`60`), leaving plenty of budget under Google Play's achievement point cap for future mini-games.

> [!NOTE]
> **Code Sync Status (`Standard` vs `Incremental`):**
> `platform/gpgs_service.gd` skips `unlock_achievement()` for `word_collector_15` (`15` steps) and `word_collector_50` (`50` steps) and syncs mastered word counts via `sync_incremental_achievements()` (`set_steps` / monotonic positive-delta `increment_achievement` persisted in `gpgs_synced_steps` inside `user://player_stats.json`), both at session end and immediately after Play Games sign-in succeeds.
