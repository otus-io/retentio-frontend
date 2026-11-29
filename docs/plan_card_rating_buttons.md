# Plan: Card Rating Buttons (1–5)

Replace the review-interval slider and the **Next** button on the card back with five rating buttons
labelled `1 2 3 4 5`. **1 = easiest, 5 = hardest.** Tapping a rating submits the review immediately and
shows the next card. The scheduling formula, the backend and `PATCH /api/decks/{id}/card` are unchanged.

## Why

- One tap per card instead of drag + **Next**.
- The slider's 100 divisions imply precision users cannot judge (1.8× vs 1.9×); five levels are enough.
- Rating **3** gives users an explicit "medium card" choice that keeps today's default interval.

## Current behaviour

`ReviewIntervalRange.fromTimestamps` ([review_interval_range.dart][range]) derives a range from the card's
`last_review` / `due_date` (same formula as [api.md](api.md), "Calculating min and max interval"):

- `I = max(300s, due_date - last_review)`, `urgency = (now - last_review) / I`
- Due or overdue (`urgency >= 1`): `min = 0.5×I`, `mid = 2×I`, `max = 4×I`
- Early (`urgency < 1`): factors shrink linearly toward `1×` (e.g. urgency 0.5 → 0.75× / 1.5× / 2.5×)
- If `max <= min` (urgency ≈ 0 or clock skew): `max = 4×min`

The slider ([deck_view_interval_slider_controls.dart][controls]) spans `min`–`max` (Hard → Easy), starts at
`mid`, and **Next** submits `selectedInterval` via `DeckStudyNextCardRequested`.

## Rating → interval mapping

Built on the existing `min` / `mid` / `max`; geometric midpoints because intervals feel multiplicative.

| Rating | Interval | Due card, `I` = 1 day |
|--------|----------|-----------------------|
| 1 (easiest) | `max` (4×) | 4d |
| 2 | `√(mid·max)` (≈2.8×) | ≈2.8d |
| 3 (medium) | `mid` (2×, today's default) | 2d |
| 4 | `√(min·mid)` (1×) | 1d |
| 5 (hardest) | `min` (0.5×) | 12h |

Edge cases:

- **Urgency ≈ 0:** `min = mid = I`, `max = 4I` → ratings 3, 4, 5 all give `I`. Accepted for now (see open
  questions).
- **Empty / invalid window** (`min = max = 0`): all ratings are `0`, matching what the slider submits today.

## Implementation steps

1. **Domain** — add `ratingIntervals` (5 values, ratings 1→5) to `ReviewIntervalRange`.
   - Verify: unit tests in `test/providers/review_interval_range_test.dart` for overdue, early, urgency ≈ 0
     and zero window.
2. **State / bloc** — store the five intervals in `DeckStudyState`, set in `_stateWithCard`. A rating tap
   sends `DeckStudyIntervalSelected(value)` then `DeckStudyNextCardRequested`; the bloc processes events
   sequentially (`asyncMap`), so no new event is needed.
   - Verify: bloc test asserts the submitted `intervalSeconds` equals the tapped rating's interval.
3. **UI** — in the controls widget, replace the slider + **Next** with a row of five `AppButton`s. Keep
   **Show answer** on the front. Keep the existing `loc.easy` / `loc.hard` captions at the row ends so the
   direction is clear (no new ARB strings). Disable buttons while a submit is in flight to avoid
   double-submits. Keep the fallback path (no flip controller → back controls shown).
   - Verify: widget tests for front (Show answer only), back (five buttons), tap → correct interval + flip
     to front, disabled while loading, fallback path.
4. **Cleanup** — remove orphans: `_IntervalLabelThumbShape`, `intervalLabelThumbPreferredSize` and
   `test/screen/deck/deck_widgets/interval_label_thumb_shape_test.dart`; the `next` ARB key in en/zh/ja
   (only used by this widget).
   - Verify: `flutter analyze` clean; grep finds no references.
5. **Existing tests** — `test/screen/deck/deck_study_screen_test.dart` taps `find.text('Next')` (lines
   ~285, 582, 639, 647, 739–755). Update them to tap a rating; this is a deliberate UI contract change.
6. **Checks** — `dart format`, `flutter analyze`, `flutter test`; 100% coverage of the diff.

Estimated size: ~150–250 lines of production code plus tests (under the 1000-line limit).

## Out of scope

- Changing the scheduling formula or `api.md` (backend and webapp untouched).
- A lapse reset ("Again" → 300s): rating 5 still keeps `0.5×`, so a forgotten long-interval card returns
  after half its interval.
- Bonus for recalling overdue cards; per-card ease / difficulty tracking.
- Keyboard shortcuts `1`–`5` on desktop.

## Open questions

- Rename the widget / file to `DeckViewRatingControls` (touches `deck_view_body.dart`)?
- Keep the "Easy … Hard" end captions, or show bare numbers only?
- Urgency ≈ 0: accept duplicate intervals, or fall back to fixed factors (0.5 / 1 / 2 / 2.8 / 4 × `I`)?
- Does the webapp need the same change for parity?

[range]: ../lib/features/deck_study/domain/value_objects/review_interval_range.dart
[controls]: ../lib/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart
