# Card Integration Tests

All tests are in `api/tests/integration/card_test.go`.

Run: `go test ./tests/integration/... -v`

## UpdateUrgentCard (`PATCH /api/decks/{id}/urgent-card`)

### TestUpdateCard

| Case | Status |
|---|---|
| Update card interval successfully | 200 |
| Unauthorized access (wrong owner) | 403 |
| Unknown fact_id | 404 |
| Missing auth token | 401 |
| Non-existent deck | 404 |
| Update visibility successfully | 200 |

### TestUpdateCardIntervalValidation

| Case | Status |
|---|---|
| Reject interval below MinInterval | 400 |
| Reject interval above MaxInterval | 400 |
| Reject zero interval | 400 |
| Reject negative interval | 400 |
| Mark card as seen after interval update | 200 |
| Reject request with no recognized fields | 400 |

### TestUpdateCardVisibility

| Case | Status |
|---|---|
| Unhide a previously hidden card | 200 |
| Reject empty request body | 400 |

### TestUpdateCardBasicVerification

| Case | Validates |
|---|---|
| Interval update | `due_date == last_review + interval`, `last_review ≈ now`, Redis matches response |
| Visibility update | `hidden_status` set, no interval fields in response, timestamps unchanged |

### TestUpdateCardFactIDVerification

| Case | Status |
|---|---|
| Matching fact_id succeeds | 200 |
| Unknown fact_id returns not found | 404 |
| Missing fact_id returns error | 400 |

## GetCards (`GET /api/decks/{id}/cards`)

### TestGetCards

| Case | Status |
|---|---|
| Returns card stats successfully | 200 |
| Returns zeros for deck with no cards | 200 |
| Unauthorized access | 403 |
| Missing auth token | 401 |
| Non-existent deck | 404 |

### TestGetCardsHiddenFilter

| Case | Validates |
|---|---|
| Returns correct hidden stats and facts | total_cards, hidden_count, hidden_facts |

## GetUrgentCard (`GET /api/decks/{id}/urgent-card`)

### TestGetNextUrgentCard

| Case | Status |
|---|---|
| Get urgent card successfully | 200 |
| Deck with no cards | 404 |
| Unauthorized access | 403 |
| Missing auth token | 401 |
| Non-existent deck | 404 |

### TestNextUrgentCardUrgencySelection

| Case | Validates |
|---|---|
| Most overdue card selected | Highest urgency wins |
| Skip hidden cards | Hidden cards excluded from selection |
| Correct interval calculations (overdue) | `min=0.5x`, `max=4x` of interval |
| Persist MinInterval/MaxInterval to Redis | Values saved after GetNext |
| Correct intervals (not-yet-due, urgency < 1) | Scaled by strength factor |
| All cards hidden returns message | 200 with explanation |
| Minimum basis interval of 600s enforced | Floors interval < 600 to 600 before ruler math |

## Review Cycle (GetUrgentCard + UpdateUrgentCard)

### TestFullReviewCycle

- Add 3 facts, get urgent card, review it, verify next card is different, verify reviewed card is "seen" in Redis.

### TestReviewCycleMinInterval

- 4 rounds always choosing `min_interval`. Verifies `due_date`, `last_review`, and Redis each round. Interval shrinks: 500 → 250 → 125 → 62.

### TestReviewCycleMaxInterval

- 4 rounds always choosing `max_interval`. Verifies `due_date`, `last_review`, and Redis each round. Interval grows: 4000 → 16000 → 64000 → 256000.

### TestMultiCardUrgencyOrdering

- 3 cards with distinct urgencies. Reviews in order: most urgent → least urgent. Verifies each round picks the correct next card.

### TestReviewDoesNotCorruptOtherCards

- Reviews 1 card, verifies the other 2 cards have unchanged `LastReview`, `DueDate`, `MinInterval`, `MaxInterval`, and `Hidden` in Redis.

### TestHideUnhideMidCycle

- Hides card 0 mid-session, verifies GetNext switches to card 1. Unhides card 0, verifies GetNext returns card 0 again.

### TestCardIndexCorrectness

- Cross-verifies `card_index` matches `fact_id` in Redis, round-trip GetNext+Update modifies correct card, card_index consistent after AddFact with spread, idempotent without mutations, correct with multiple templates.

## PostponeReviews (`POST /api/decks/{id}/postpone`)

Tests, also for the preview (`GET`) and the `postpone_suggested` meta of the next card, are in
`retentio-backend/api/tests/integration/postpone_test.go` and `retentio-backend/api/tests/unit/postpone_test.go`.
