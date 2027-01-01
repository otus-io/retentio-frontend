# Offline learning business rules

Chinese: [offline_learning_logic_zh.md](offline_learning_logic_zh.md)

This document describes the **implemented** offline-learning rules. Design background, API fields, and storage shapes are in [offline_learning_cache_plan.md](offline_learning_cache_plan.md). Code lives in `lib/features/offline_learning/`.

A downloaded deck is dealt and reviewed on device. Progress is stored locally first, then uploaded under the rules below. Decks that are not downloaded stay on the online APIs.

## Scope

Supported:

- Open, flip, review, and hide cards on a downloaded deck while offline.
- Filter by cached fact tags.
- Deck list shows only downloaded decks while offline, with locally computed stats.
- Upload reviews and hides, then refresh review counters.

Not supported:

- Creating, editing, or deleting decks or facts while offline.
- Uploading media, importing, or syncing shared decks while offline.
- Deleting a card while offline (the server delete must succeed first).
- Downloading video or JSON media.

## Account

Offline data is separated by login username. If the device has no username yet, the app fetches the profile while online and stores it. If the account cannot be identified while offline, offline mode stays off and study and the deck list use the online APIs.

After logout, a different account does not see the previous account’s decks or pending uploads.

## Download

A deck is available for offline study only after one download finishes. A failed attempt leaves it not ready. A later refresh failure does not revoke a deck that is already ready.

Triggers:

- After a successful Discover import, the app downloads the **imported deck** in the background. Import does not wait, and a download failure does not change the import result.
- Opening that deck’s study screen downloads it, or refreshes a ready deck at most once an hour. A refresh where some media file failed does not count, so the next opening refreshes again.
- Adding or editing a fact from the study screen refreshes the deck in the background. The next card shows at once from the current copy and is redrawn when the refresh finishes. A download already running may have listed the deck before the edit, so this refresh runs again after it instead of sharing it.
- While logged in, the main shell uploads progress only. It does not re-download every deck.

Each download:

1. Updates the deck name, fields, rate, source, and review counters. Existing tags are kept. If an upload refreshed the counters while the download ran, those newer counters are kept instead.
2. Pages through every fact and replaces facts with the same ID. Paging can skip facts when the deck changes meanwhile, so deletions use the full fact ID list: facts not in it are deleted on device. If that list cannot be read, no fact is deleted.
3. Replaces the schedule of every card with the server’s, except cards with unconfirmed local changes, pending uploads, or a local change made while the card list was loading. Cards no longer on the server are deleted with the same exceptions (a pending upload gets a 404 and removes its card).
4. Downloads audio and images referenced by facts. Files already on disk are skipped. One file failing is logged and skipped. Video and JSON are not downloaded; study still points them at network URLs, which do not open offline.

Concurrent downloads of the same deck share one run.

Different decks download side by side, within limits shared by all of them: 16 decks fetch facts at once, and 6 media batches run at once. On iOS the system gets all media batches and decides itself how many run, as it goes on with them while the app is suspended. A deck gives up its place among the 16 before its media starts, so large media does not hold up the facts of other decks. Media batches are handed to the system downloader, which repeats a failed batch up to 3 times. Debug builds fetch the batches inside the app instead.

Android cuts the network of apps in the background. While decks download, the app therefore runs a foreground service with a plain notification, so that downloads can go on after the user leaves. The app does not ask for the notification permission; without it, Android 13 and later do not show the notification in the drawer. Android starts the service only while the app is in front, and Android 15 and later limit it to about 6 hours a day. Without the service, and on other platforms, facts and cards wait until the app is back.

When media batches keep failing, the app waits before it goes on (1, 2, 4 seconds and so on, at most 30). Batches cut off together count as one failure, and every saved file starts the count over. After 8 retries in a row without a saved file, the deck’s remaining files are fetched one by one. If the device is offline, the deck pauses instead. It continues when the network is back while the app is in front or the service still runs for another download, and otherwise when the app is back. A batch failing in the background without the service also pauses the deck, until the app is back.

Leaving the app without that service, including turning the screen off, does not count as a failure. The download stays in progress and continues when the app is in the foreground again; if the device is offline then, it waits and continues when the network comes back. It keeps the fact pages already fetched and continues from the next page, or with the media, skipping files already saved, and the progress bar does not go back. That progress is saved on the device, so a download cut off by closing the app continues the same way when the deck list resumes it. If the number of facts changed meanwhile, the facts are fetched again from the first page. If an imported deck moved to another published version meanwhile, the facts are fetched again and the progress bar starts over. After the last fact page, every fact id the server lists must have been received; otherwise the fact pages are fetched again once. A failure while the app stays in front still needs a retry.

Removing a deck or clearing the account’s data first stops the running download at its next step (dropping a half-written media file) and waits for it, and no new download starts until the removal is done. Otherwise the download would write the deck back as ready.

## Deck list

- Online: show the server list. Stats for downloaded decks are replaced with the local computation (see Stats).
- Offline: list only downloaded decks.
- The network looks up but the server is unreachable: list downloaded decks when any exist; otherwise the list errors.
- If the offline store cannot be opened, fall back to the server list.
- After a successful server delete, remove that deck’s local copy and media files no other downloaded deck uses. A local cleanup failure does not undo the delete. A rejected delete keeps the local copy.

The app checks the shared-deck badges when the deck list loads or reloads and when the user returns to it, not on a timer. While offline, it does not check and does not show these badges; with the list open, it checks once the network is back.

## Study

When the study screen opens, it chooses local or online for that deck and **does not switch for the rest of the visit**. If the download finishes only after the screen opened online, the user must leave and enter again to study from the local copy. Offline without a local copy, each next card checks again, so a copy finished meanwhile is used.

| On entry | Behavior |
| --- | --- |
| Downloaded | Deal locally. While online, a background refresh still updates facts, media, and cards (see Download); cards with local changes keep their schedule. |
| Not downloaded, online | Use the online next-card API. |
| Not downloaded, offline | Ask the user to connect and download. No card is dealt. |

The next card updates the screen from the local result immediately. The upload is not on that path.

Tags: the saved tags show at once. While online, the deck’s tags are then refreshed and saved. An empty online result, including a failed request, keeps the cache. Offline study uses the cache only. A tag filter keeps cards whose facts have that tag. An empty filtered set shows the empty-filter state, not the download prompt.

Dealing uses only cards that still match a local fact. Front and back are built on the spot from the card template, the fact, and the deck fields. They are not stored as a separate display row. Audio and images prefer the local file, then the network URL.

## Postpone reviews

A deck offers to postpone cards before its first card, at most once per deck per local day: after at least 3 days without a review when at least 3 days’ worth of cards is due. Due cards are seen and unseen cards together, and at most the whole break can be skipped. The same check runs when the user returns to a deck left open; if the card cannot be loaded again then, a retry screen replaces the old card. Design: `retentio-backend/docs/WIP-postpone-reviews.md`.

- **Downloaded decks** work the same online and offline. The check and the preview use the local cards with the backend's rules. Skipping moves the local cards and queues the request in one write, so the user goes on at once.
- **Upload order:** a queued postpone waits for every earlier operation of its deck, and later ones wait for it. A rejected review therefore holds it until the user retries or discards that review. The request carries the time of the skip, so the server moves the cards as of then.
- **New cards that pile up** need no prompt: when more than one day’s worth is due, loading a card first moves the unseen cards later, by the fewest whole hours that leave at most that many due. The queue stops before its earliest visible card would move past now, so more can stay due for up to an hour. When that card is less than an hour overdue, nothing moves. The first review of a new card does the same as of that review, since more cards can fall due while it is open. Nothing is queued for it, because the server does the same before it saves that review. Hiding a new card instead of reviewing it can leave the two schedules about one new card's spacing apart, rounded to whole hours. This is accepted: the next download of the cards settles it.
- **While it is queued**, a card refresh changes no local card, because the server still lists the old schedule.
- **Once the server answered**, the cards are downloaded again, also after a success: a device clock that is off moves them differently. Cards with newer queued reviews are kept. If that download fails, each later sync tries it again; the local cards can be studied meanwhile.
- **If the server refuses it** (400, 403, 404 or 409, also after a lost response), the operation is dropped and its schedule wins. The local copy is marked outdated until the cards were downloaded. Until then no local card is dealt, not even one prefetched before; the card on screen can still be answered; the study screen shows a retry button, and the deck list uses the server counts while online. No review is lost.
- **Not downloaded yet:** online only, and the server decides. A first download running during the request may hold the old schedule, so the outdated mark is saved for that deck and the finished download keeps it. A download that requests the cards after the server has answered the postpone, or two minutes after a request without a clear answer, clears it.
- **Without local storage** (it could not be opened) nothing is offered, since an existing copy could not be kept in step.

## Card selection

Same rules as backend `GetNextCard` with a `mode`:

| Mode | Cards | Order |
| --- | --- | --- |
| `due` | Due cards | Urgency, highest first |
| `ahead` | Due cards, and seen cards last reviewed at least 12 hours ago | Due cards first, then urgency |
| `again` | Due cards and all other seen cards | Due cards first, then urgency |
| `unseen` | Unseen cards that are not due yet | Earliest due time first |

- Skip hidden cards, and cards whose interval (due − last review) is ≤ 0.
- Urgency = elapsed time ÷ interval, computed as 32-bit floats.
- Ties use the smaller ID.
- The following card in that order is prefetched for the UI.
- If last review is in the future, the card is shown with it clamped to now and the same interval. Nothing is saved until the user reviews the card, so leaving keeps an unseen card in its place in the queue.
- With `due` and no due card, the counts for the done screen (`meta.more` in the API) also come from the local cards, so studying more never waits for the network. Design: `retentio-backend/docs/WIP-study-more.md`.

Review: last review is the earlier of the requested time and now. The new due time is last review + interval. Hide and unhide: change that card's hidden mark. Both write locally at once and append one pending upload each. Review and hide are never sent in the same request.

Correcting a recent review sends the same review again with another interval and its original time, so it is not counted twice. It is refused when the card changed since. The last 20 reviewed cards of each deck are remembered on the device (ids and times only), with the schedule from before the review, which gives the original scale.

## Stats

For a downloaded deck these numbers are recomputed locally and update as soon as the user reviews or hides:

- Card count, fact count, unseen, reviewed, due, hidden, new cards today, last reviewed at.
- Unseen: not hidden, and the interval is exactly 1 second.
- Due: not hidden, and due time ≤ now.
- New today: the create day (UTC) is today.

Lifetime and today review counts are not recomputed from local cards. They are the counters from the last server alignment, plus not-yet-uploaded reviews for this deck, without corrections. After a UTC day boundary, and until the next alignment, today’s count starts at 0 and adds only pending reviews created today.

Stats include every local card. Dealing drops cards with no matching fact, so the two can disagree.

## Sync

Each pending upload has a sequence number. Earlier actions are sent first. The request carries `Idempotency-Key` (that record’s ID).

When uploads run:

- After a review or hide: only when pending records are ≥ 100.
- Also without waiting for 100: entering the logged-in main shell, entering study, pausing or resuming the app, the network returning, and leaving those screens.
- Tapping the sync status: upload immediately and ignore backoff.
- Offline: skip the upload.

Per record:

| Result | What happens |
| --- | --- |
| Success | Remove it from the queue. If that card has no newer pending upload, replace the local schedule or hidden flag with the server response and clear the unconfirmed mark. |
| 401 | Stop the rest of this batch. Status becomes “Re-login required”. Records already sent are removed, and this batch does not refresh review counters. |
| 400 | Mark it failed and continue with other cards’ records. |
| 404 | Remove the record and the local card, then continue. |
| Network error | Back off this record (30s, 2m, 10m, 30m, 2h, then stay at 2h) and stop the batch. |
| Other HTTP | Back off this record the same way and continue with other cards’ records. After 8 HTTP errors it is marked failed. |

Records are FIFO per card: a failed record, or one waiting out its backoff, holds back every later record of the same card, so a newer schedule never lands before an older one. Other cards keep uploading.

The server ignores `Idempotency-Key`, so a review whose request failed with a network error may already be applied. Before resending such a review, the app reads the server card list (once per deck per batch). If the server card already has that review’s schedule, the record is confirmed from it and not sent again, so the review is not counted twice. Otherwise it is resent. If the list cannot be read, the record waits for the next run instead of being resent.

Failed records are not sent again automatically. From the “Sync failed” status the user can **retry** (send them now, followed by the records they held back) or **discard** them (local card changes are kept, and the held records upload as usual). A card with nothing else queued loses its unconfirmed mark, so later downloads update its schedule again.

For each deck that had a success in the batch, the app fetches deck detail once and updates only the lifetime and today review counts. If that request fails, the deck is retried on the next upload run while the app stays open.

These background reads (server card list, deck detail) do not log the user out on HTTP 401. Like a 401 on an upload, they stop the batch and the status becomes “Re-login required”; records already sent stay removed, and decks whose counts were not refreshed are retried on a later run. Other read failures do not change the status. The server card list does not replace local schedules.

Status shown in the UI (hidden once synced), in this order:

1. Re-login required
2. Sync failed (a failed record is in the queue, or the upload threw)
3. Offline
4. Syncing
5. Pending sync
6. Synced

Network failures, and HTTP errors still in backoff, stay on “Pending sync” or “Offline”. They do not show “Sync failed”.

## Logout

Empty queue: delete that account’s offline data and media, then log out.

When the queue is not empty, ask:

- **Sync and log out**: upload now. If the queue empties, clear data and log out. If anything remains, ask whether to keep or discard.
- **Keep and log out**: leave the data on device. The same account uploads it again after the next login.
- **Discard and log out**: delete the data, including reviews that were not uploaded.
- **Cancel**: do not log out.

Before deleting, the app stops running downloads and uploads and waits for the request in flight, so they cannot write deleted data back. Removing a deck does the same for that deck.

An offline-store error does not block logout.
