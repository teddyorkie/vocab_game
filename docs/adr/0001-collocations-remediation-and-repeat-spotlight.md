# Deferred Individual Remediation and Unsolved Repeat Spotlights in Collocations

MatchSession assumes every non-grid Round has a fixed queue generated up front and ends immediately on the first valid guess, giving penalized players only a brief lockout. For **Collocations**, we decided to keep live races fast while enforcing learning via three deliberate exceptions: (1) each player gets at most 2 attempts per Round with a 2s lockout on miss #1, (2) in-match **Repeat Spotlight** rounds using the **Second Example** are dynamically inserted into the Match queue *only* when nobody solves a Round (triggering a 6.5s shared review hold), and (3) any player who chooses wrong during a Round solved by someone else receives a personal, 10s-locked **Post-Match Remediation** walkthrough of their missed **Word Partnerships** before **Summary** (while deferring incoming rematch invites until dismissal).

## Considered Options

- **Freeze the whole Match room during Solo-style remediation popups:** Rejected because 3+ player family matches would stall repeatedly for everyone whenever one player misclicks, or invite intentional stalling.
- **Keep 3.5s auto-advance and unlimited guesses without repeat/remediation:** Rejected because 4-choice buttons invite button-mashing and fast siblings end rounds before anyone absorbs the missed **Word Partnership**.
- **Re-queue every individually missed item as a Repeat Spotlight:** Rejected because a 25-round match would repeatedly re-test pairs one sibling already mastered; deferring single-player misses to **Post-Match Remediation** preserves match flow while holding everyone accountable.

## Consequences

- `GameModule` owns mode-specific attempt limits, structured penalty/remediation metadata, peer-left exhaustion checks (`on_peer_left`), and **Repeat Spotlight** eligibility/construction (`should_schedule_repeat_round`, `build_repeat_round`).
- `MatchSession` tracks per-round player attempts (`_round_state`), schedules **Repeat Spotlight** rounds into `_word_queue` via `GameModule`, and aggregates per-**Player** `_peer_personal_missed` items emitted at match end (`get_local_personal_missed()`).
- Clients consume uniform `MatchSession` penalty events via `ArcadeBoardBase.on_penalty()` and display the **Post-Match Remediation** overlay from `MatchSession.get_local_personal_missed()`, queuing any `rematch_requested` invite until dismissal.
