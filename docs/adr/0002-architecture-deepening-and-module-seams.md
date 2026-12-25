# Architecture Deepening & Module Seams (`#1`–`#5`)

Following the December 24, 2026 codebase architecture review, WordSpark Arcade refactored its core game, session, transport, platform, and UI layers behind explicit, testable module seams.

- **Interactive Visual Architecture Review (tracked copy):** [docs/architecture-review-20261224-230620.html](../architecture-review-20261224-230620.html)
- **Original Local Review Report URI:** [architecture-review-20261224-230620.html](file:///C:/Users/qle/AppData/Local/Temp/architecture-review-20261224-230620.html)

## Connected Refactor Issues & Commits

1. **Issue [#1](https://github.com/teddyorkie/vocab_game/issues/1) — Unify Solo and Multiplayer Round Engines Behind One Session Module** (`e3a22a1`)
   - Collapsed duplicated Solo/Endless/MP timers, lockouts, progressive hints, and scoring inside [MatchSession](../../network/match_session.gd), turning [main.gd](../../main.gd) into a thin UI shell.
2. **Issue [#2](https://github.com/teddyorkie/vocab_game/issues/2) — Put a `MatchTransport` Seam Between `MatchSession` Rules and Sockets** (`e3a22a1`)
   - Extracted [MatchTransport](../../network/match_transport.gd), [ENetMatchTransport](../../network/enet_match_transport.gd), [WsRelayTransport](../../network/ws_relay_transport.gd), [LoopbackMatchTransport](../../network/loopback_match_transport.gd), and [RelayDirectory](../../network/relay_directory.gd) so round rules never branch directly on transport internals.
3. **Issue [#3](https://github.com/teddyorkie/vocab_game/issues/3) — Split `ProfileStore` and `PlayGamesPort` Adapters Out of `Platform`** (`5a2957d`)
   - Extracted durable JSON atomic save/mastery logic into [ProfileStore](../../platform/profile_store.gd) and Google Play Games Services into [PlayGamesPort](../../platform/play_games_port.gd) + [AndroidPlayGamesAdapter](../../platform/android_play_games_adapter.gd) + [FakePlayGamesAdapter](../../platform/fake_play_games_adapter.gd).
4. **Issue [#4](https://github.com/teddyorkie/vocab_game/issues/4) — Complete the Playable `GameModule` and `ArcadeBoardBase` Seam Across All Modes** (`136c9b1`)
   - Unified all Hub games behind [GameModule](../../games/game_module.gd), [GameRegistry](../../games/game_registry.gd), and [ArcadeBoardBase](../../games/arcade_board_base.gd), eliminating `enum GameType` switches and duplicate guide/feedback formatters.
   - New modes such as **Collocations** (`#6`, [CollocationsModule](../../games/modules/collocations_module.gd)) plug directly into this contract cleanly.
5. **Issue [#5](https://github.com/teddyorkie/vocab_game/issues/5) — Extract `WordBank` and `ModalFocus` Out of `main.gd` and Fix `ScrollWrap` Layout Oscillation** (`00b3352`)
   - Moved JSON bank loading/filtering into [WordBank](../../games/word_bank.gd), centralized modal focus/background input locks into [ModalFocus](../../ui/modal_focus.gd), and locked `ScrollWrap` vertical scroll mode (`SCROLL_MODE_RESERVE`) to eliminate width-wrap resize jitter.

## Consequences

- Adding new games (including **Collocations** and compact 7-logo Hub cards) requires only implementing a `GameModule` + `ArcadeBoardBase` subclass and registering it in `GameRegistry`.
- Headless tests exercise real module and transport seams (`LoopbackMatchTransport`, `FakePlayGamesAdapter`, `WordBank`, `ModalFocus`) without mutating private UI state.
