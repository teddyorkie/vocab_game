# WordSpark Arcade

An educational word, math, and pattern game collection supporting timed Solo, Endless, and fast-paced family Multiplayer **Matches**.

## Language

**MatchSession**:
An active Solo, Endless, or multiplayer play **Session** consisting of a sequential queue of **Rounds** for one or more **Players**.
_Avoid_: Game loop, lobby controller

**Round**:
A single timed puzzle, equation, board, or sentence prompt within a **MatchSession** whose outcome awards points, updates a **Player**'s streak, and records solved history.
_Avoid_: Turn, level, stage

**Boss Round**:
A designated multiplier **Round** (such as the fifth or final prompt) with elevated constraints and double score rewards.
_Avoid_: Bonus level, hard turn

**Family Medley**:
A mixed-mode **MatchSession** playlist that cycles across all 6 sub-games with per-**Round** default timers.
_Avoid_: Shuffle mode, playlist

**MatchTransport**:
The communication seam carrying serialized **MatchSession** packets and peer lifecycle events between **Players**.
_Avoid_: Socket wrapper, network service

**RelayDirectory**:
Pre-match discovery of cloud **Room** availability and host metadata before joining an active **MatchTransport**.
_Avoid_: Lobby prober, wake client

**ProfileStore**:
Durable local persistence for **Player** career statistics, word mastery, topic stars, badges, and preferences.
_Avoid_: Stats manager, save helper

**PlayGamesPort**:
The seam connecting **Player** achievements and leaderboards to Google Play Games Services or a test fake.
_Avoid_: GPGS client wrapper

**WordBank**:
The curated collection of English anagram, word-formation, and **Collocations** prompts partitioned by CEFR level, topic/**Partnership Type**, and **Boss Round** eligibility, filtered with anti-repeat and **Player** mastery rules from **ProfileStore**.
_Avoid_: Word list, dictionary cache

**GameModule**:
A pluggable game-mode definition providing prompt generation, answer validation, scoring, and interactive board presentation for one mode within **MatchSession**.
_Avoid_: Game type handler, mode switch

### Collocations

**Collocations**:
The hub **Game** (`id: "collocations"`) in which players complete a natural English sentence gap by choosing the matching **Word Partnership**.

**Word Partnership**:
A natural multi-word combination whose words habitually appear together—either a **Collocation** or a **Phrasal Verb**.
_Avoid_: Word pair (too narrow for three-word expressions or phrasal verbs), phrase type

**Collocation**:
A habitual combination of words that sound natural together to fluent speakers (such as Verb + Noun, Adjective + Noun, Adverb combinations, or Fixed Phrases).

**Phrasal Verb**:
An idiomatic combination of a verb plus one or more particles (prepositions or adverbs) whose meaning works as a single unit.

**Partnership Type**:
The linguistic category filter used inside **Collocations**: Verb + Noun, Adjective + Noun, Adverbs, Phrasal Verbs, or Fixed Phrases.
_Avoid_: Category type, game type, difficulty

**Remediation Dialog**:
A blocking learning prompt displaying a **Second Example**, usage note, and any alternative natural answers—shown immediately in Solo (pausing the **MatchSession** timer) on a player's first wrong answer in a **Round**, and shown at match end to each multiplayer **Player** for the **Word Partnerships** they personally missed during solved **Rounds**.

**Second Example**:
An independent real-life sentence demonstrating the same **Word Partnership** in a fresh context, used inside the **Remediation Dialog**, shared timeout review, or a **Repeat Spotlight**.

**Repeat Spotlight**:
A follow-up **Round** automatically re-queued later inside the same **MatchSession** *only* when nobody solved an earlier **Collocations** **Round**, testing the family with its **Second Example**.

### WordStack Arena

**WordStack Arena**:
A falling-block **Collocations** mode (`id: "wordstack"`) for Solo or 2–4 **Players** in which each **Player** pairs bare-anchor blocks falling down their personal well using a **Smart Word Bank**, firing **Garbage Blocks** at the leading rival.
_Avoid_: Duel, Collocation Duel, WordStack Duel

**Smart Word Bank**:
A six-slot hand of candidate partner words maintained for a **Player** during **WordStack Arena** that refills slot-by-slot on each match, guarantees exactly one valid partner for the active block, and never includes another valid partner for that anchor as a distractor.
_Avoid_: Word pool, option tray

**Rival Mini-Well**:
A compact read-only status gauge showing another **Player**'s (or Solo AI opponent's) stack height, streak, score, incoming **Garbage Blocks**, and knockout state without allowing target selection mid-drop.
_Avoid_: Opponent board, side screen

**Garbage Block**:
A locked, cracked row pushed onto the bottom of a **Player**'s well by an opponent's streak or **Power Block** clear; pending incoming **Garbage Blocks** can be canceled by clearing before they land, and landed rows are cleared only by **Power Blocks** or **Boss Blocks**.
_Avoid_: Penalty row, attack block

**Power Block**:
A special falling block drawn from **Word Forge** (four-choice, no typing) or **Anagram** (scrambled letter tiles) that triggers Slow-Mo drop speed while active, clears two stacked/garbage rows on solve, and sends two **Garbage Blocks** to the leading rival.
_Avoid_: Bonus block, special round

**Boss Block**:
A high-value falling **Collocations** block inside a **WordStack Arena** **Round** worth double points that clears one **Garbage Block** row when matched—distinct from a **Boss Round**.
_Avoid_: Boss wave, Boss Round

