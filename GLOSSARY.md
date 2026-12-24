# WordSpark Arcade

An educational word, math, and pattern game collection supporting timed Solo, Endless, and fast-paced family Multiplayer **Matches**.

## Language

**MatchSession**:
An active Solo, Endless, or multiplayer play **Session** consisting of a sequential queue of **Rounds** for one or more **Players**.
_Avoid_: Game loop, lobby controller

**Round**:
A single timed puzzle prompt within a **MatchSession** whose outcome awards points, updates a **Player**'s streak, and records solved history.
_Avoid_: Turn, level, stage

**Boss Round**:
A designated multiplier **Round** (such as the fifth or final prompt) with elevated constraints and double score rewards.
_Avoid_: Bonus level, hard turn

**Family Medley**:
A mixed-mode **MatchSession** playlist that cycles across multiple sub-games with per-**Round** default timers.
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
The curated collection of English anagram and word-formation puzzle prompts partitioned by CEFR level, topic, and **Boss Round** eligibility, filtered with anti-repeat and **Player** mastery rules from **ProfileStore**.
_Avoid_: Word list, dictionary cache

**GameModule**:
A pluggable game-mode definition providing prompt generation, answer validation, scoring, and interactive board presentation for one mode within **MatchSession**.
_Avoid_: Game type handler, mode switch
