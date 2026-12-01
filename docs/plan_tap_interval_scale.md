# Plan: Tap the Interval Scale to Review

Keep the review-interval scale on the card back, but remove the **Next** button: one tap anywhere on the scale
picks that interval and submits the review. The scheduling formula, the backend and
`PATCH /api/decks/{id}/card` are unchanged.

## Contents

- [Why](#why)
- [Current behaviour](#current-behaviour)
- [Proposed interaction](#proposed-interaction)
- [Colour spectrum](#colour-spectrum)
- [Edge cases](#edge-cases)
- [Algorithm impact](#algorithm-impact)
- [Implementation steps](#implementation-steps)
- [Out of scope](#out-of-scope)
- [Open questions](#open-questions)

## Why

- One tap per card instead of drag + **Next**.
- Keeps the continuous scale: users still choose any interval between `min` and `max`.
- No false precision: numbers are hidden by default, so users tap by feel (colour + **Hard** / **Easy**); the
  exact value is one press-and-hold away.
- Smaller change than rating buttons: the slider, its thumb label and the interval formula all stay.

## Current behaviour

`ReviewIntervalRange.fromTimestamps` ([review_interval_range.dart][range]) derives `min` / `mid` / `max` from
the card's `last_review` / `due_date` (formula in [api.md](api.md), "Calculating min and max interval").

The slider ([deck_view_interval_slider_controls.dart][controls]) spans `min`–`max` (Hard → Easy, linear in
seconds, 100 divisions) and starts at `mid`. `onChanged` stores the value via
`requestDeckStudyIntervalSelected`; **Next** submits it via `requestDeckStudyNextCard` and flips the card to
the front.

## Proposed interaction

Flutter's `Slider` already moves the thumb to the tapped position and calls `onChangeEnd` when the pointer
lifts, for both taps and drags. So:

- **Tap anywhere on the track** → thumb jumps there → on release, submit that interval and show the next card.
- **Tap the thumb** (still at `mid`) → submits `mid`, so accepting the default is also one tap.
- **Drag** still works and submits on release.
- `onChanged` keeps updating `selectedInterval` during the gesture; `onChangeEnd` does the submit.
- **Show answer** stays on the front; the **Next** button is removed from the back.

**Numbers hidden by default, shown while held.** At rest the scale shows no intervals: the `min` / `max`
labels under **Hard** / **Easy** are removed (captions stay) and the thumb is a plain dot. Between
`onChangeStart` (pointer down) and `onChangeEnd` (pointer up) the thumb shows the interval label, so:

- a quick tap submits without showing a number;
- press and hold reveals the value at that spot; dragging updates it; lifting submits.

Lifting always submits, so a user cannot peek at a value without committing it; see the open question on undo.

For a due card with `I` = 1 day, the scale runs 12h → 4d; `mid` (2d) sits at about 43% of the track.

## Colour spectrum

Paint the track as a continuous hue sweep so the colour under the finger tells the user what they are choosing:
warm = hard (review sooner), cool = easy (review later).

```text
min (Hard)                  mid (default)                  max (Easy)
red → orange → yellow   →   green   →   teal → blue
0°                          120°                           220°   (hue)
```

- **Interpolate hue, not RGB.** `HSVColor.lerp` passes through orange, yellow and green; an RGB lerp from red to
  blue turns muddy purple-brown in the middle.
- **Two segments anchored at `mid`.** Red → green over `min…mid`, green → blue over `mid…max`. The green stop
  sits at `(mid − min) / (max − min)`, so "normal" always lines up with the default thumb, wherever `mid` falls
  for early reviews.
- **Tone down yellow.** Lower its value (or use amber) so the track stays readable on light backgrounds; use
  slightly lighter colours in dark mode.
- **Thumb follows the colour.** Tint the thumb with the track colour at the current value.
- **Colour is not the only cue.** The **Hard** / **Easy** captions give direction and press-and-hold shows the
  exact value; a red-green colour-blind user may see the left half as one band, but the blue end stays distinct.
- **Collapsed range:** when `min = max`, paint the track a single green.

## Edge cases

- **Double submit:** disable the slider (`onChanged: null`) while a submit is in flight (`state.isLoading`).
- **Collapsed range (urgency 0):** after [#102][fix] the range is a single point (`min = mid = max = I`). The
  widget widens it to `min + 1` for Flutter's assert, so clamp the submitted value to the state's real
  `min`/`max`; any tap then submits `I`.
- **Empty / invalid window** (`min = max = 0`): submits `0`, matching what **Next** submits today.
- **No flip controller:** keep the existing fallback that shows the back controls.

## Algorithm impact

None to the formula: the scale and its attenuation are unchanged, and the client still sends only the chosen
interval.

- The two range bugs found while reviewing the rating-button version (negative urgency for overflow cards
  served early, and the `max = 4×min` fallback at urgency 0) are fixed separately in [#102][fix]. Merge it
  first.
- No lapse reset: the left end is still 0.5×, so a forgotten 100-day card returns in 50 days (out of scope).

## Implementation steps

1. **Controls widget** — in [deck_view_interval_slider_controls.dart][controls], add `onChangeEnd` that clamps
   the value to `state.minInterval`/`state.maxInterval`, calls `requestDeckStudyIntervalSelected`, then
   `requestDeckStudyNextCard` and `flipController?.showFront()`. Set `onChanged`/`onChangeEnd` to `null` while
   loading. Render the back without the **Next** `AppButton`; keep **Show answer** on the front.
   - Hide numbers at rest: remove the `min` / `max` interval `Text`s (keep the **Hard** / **Easy** captions).
     Track a local `pressed` flag set in `onChangeStart` and cleared in `onChangeEnd`; use
     `_IntervalLabelThumbShape` only while pressed, a plain round thumb otherwise.
   - Verify: widget tests for tap at a track position → submitted `intervalSeconds` matches; drag → one submit
     on release only; disabled while loading; collapsed range submits `I`; front shows only **Show answer**;
     fallback path; no interval text at rest; label shown after pointer down and gone after release.
2. **Colour spectrum** — add a pure `intervalScaleColor(value, min, mid, max, brightness)` helper and a custom
   `SliderTrackShape` that paints the gradient from it; set `thumbColor` from the same helper.
   - Verify: unit tests for the helper (red at `min`, green at `mid`, blue at `max`, segment midpoints, collapsed
     range, dark mode); widget test that the thumb colour changes with the value.
3. **Cleanup** — remove the `next` ARB key in en/zh/ja if nothing else uses it.
   - Verify: `flutter analyze` clean; grep finds no references.
4. **Existing tests** — `test/screen/deck/deck_study_screen_test.dart` taps `find.text('Next')` (lines ~285,
   582, 639, 647, 739–755). Change them to tap the slider; this is a deliberate UI contract change.
5. **Checks** — `dart format`, `flutter analyze`, `flutter test`; 100% coverage of the diff.

Estimated size: ~100–150 lines of production code plus tests (interaction ~40–80, colour spectrum ~60).

## Out of scope

- Changing the scheduling formula or `api.md` (backend untouched).
- A lapse reset ("Again" → 300s).
- A logarithmic scale (see open questions).
- Keyboard shortcuts on desktop.

## Open questions

- Accidental taps submit immediately: is that acceptable, or do we want a short undo?
- Switch the scale to logarithmic so `mid` sits at the visual centre and short intervals get more room?
- Does the webapp need the same change for parity (HeroUI `Slider` has `onChangeEnd`)?

[range]: ../lib/features/deck_study/domain/value_objects/review_interval_range.dart
[controls]: ../lib/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart
[fix]: https://github.com/otus-io/retentio-frontend/pull/102
