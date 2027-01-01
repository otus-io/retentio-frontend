🌐 [English](api.md) | [中文](api_zh.md)

---

# Retentio API Guide

This guide is the Retentio REST API contract: endpoints, request bodies, and responses.

## Table of Contents

- [Prerequisites](#prerequisites)
- [API Reference](#api-reference)
- [1. Authentication](#1-authentication)
  - [Create a User](#create-a-user)
  - [Login](#login)
  - [Authorize](#authorize)
  - [Logout](#logout)
  - [Forgot Password](#forgot-password)
  - [Reset Password](#reset-password)
  - [Verify Email](#verify-email)
  - [Resend Verification](#resend-verification)
  - [Change Email](#change-email)
  - [Change Display Name](#change-display-name)
  - [Delete Account](#delete-account)
- [1.1 User Profile](#11-user-profile)
- [2. Decks](#2-decks)
  - [Create a Deck](#create-a-deck)
  - [Get a Single Deck](#get-a-single-deck)
  - [List All Decks](#list-all-decks)
  - [Update a Deck](#update-a-deck)
  - [Delete a Deck](#delete-a-deck)
  - [Postpone reviews](#postpone-reviews)
  - [Deck sharing (overview)](#deck-sharing-overview)
  - [Field tag list](#field-tag-list)
  - [Deck catalog](#deck-catalog)
  - [Publish a deck](#publish-a-deck)
  - [Publish preview (unpublished changes)](#publish-preview-unpublished-changes)
  - [Import a published deck](#import-a-published-deck)
  - [Get import updates (diff)](#get-import-updates-diff)
  - [Sync an imported deck](#sync-an-imported-deck)
  - [Sharing: extended deck & fact behavior](#sharing-extended-deck--fact-behavior)
  - [Import overlays & contributions](#import-overlays--contributions)
    - [Private overlay fact mutations](#private-overlay-fact-mutations)
    - [Submit contributions (importer)](#submit-contributions-importer)
    - [Author contribution inbox](#author-contribution-inbox)
- [3. Facts](#3-facts)
  - [Add Facts](#add-facts)
  - [Get all facts](#get-all-facts)
  - [Get one fact](#get-one-fact)
  - [Update a fact](#update-a-fact)
  - [Delete a fact](#delete-a-fact)
- [4. Tags](#4-tags)
  - [Create a tag](#create-a-tag)
  - [List your tags](#list-your-tags)
  - [List tags for deck or fact pickers](#list-tags-for-deck-or-fact-pickers)
  - [Get one tag](#get-one-tag)
  - [Update a tag](#update-a-tag)
  - [Delete a tag](#delete-a-tag)
  - [Associate a tag with a deck](#associate-a-tag-with-a-deck)
  - [Remove a tag from a deck](#remove-a-tag-from-a-deck)
  - [List tags on a deck](#list-tags-on-a-deck)
  - [Associate a tag with a fact](#associate-a-tag-with-a-fact)
  - [Remove a tag from a fact](#remove-a-tag-from-a-fact)
  - [List tags on a fact](#list-tags-on-a-fact)
  - [List facts that have a tag](#list-facts-that-have-a-tag)
- [5. Cards](#5-cards)
  - [Add a card for an existing fact (e.g. reversed)](#add-a-card-for-an-existing-fact-eg-reversed)
  - [Get Next Urgent Card](#get-next-urgent-card)
  - [Review a Card](#review-a-card)
  - [Hide a Card](#hide-a-card)
  - [Delete a Card](#delete-a-card)
  - [Get card stats](#get-card-stats)
  - [Reviews by day](#reviews-by-day)
- [6. Media (Audio / Images)](#6-media-audio--images)
  - [Upload media](#upload-media)
  - [List media](#list-media)
  - [Get media metadata](#get-media-metadata)
  - [Download media](#download-media)
  - [Delete media](#delete-media)
  - [Using media in facts](#using-media-in-facts)
- [7. Quality](#7-quality)
  - [Quality catalog](#quality-catalog)
  - [Quality stats](#quality-stats)
  - [Fact quality](#fact-quality)
  - [Contributions (quality-related)](#contributions-quality-related)
- [Error responses reference](#error-responses-reference)
- [Response examples reference](#response-examples-reference)
- [Next Steps](#next-steps)

---

## Prerequisites

- Base URL:
  - **Local**: <http://localhost:8080>
  - **Production**: <https://api.retentio.app:8443>
- Any HTTP client works (curl, HTTPie, Postman, …).

> **Timestamp convention:** All timestamps in the API use **UTC**.
> ISO 8601 strings use the `Z` suffix (e.g., `2026-02-08T12:00:00Z`).
> Unix timestamps are seconds since the Unix epoch
> (1970-01-01T00:00:00Z). Clients must convert to/from local time
> on their side. Exception: fact `created_at` is in **microseconds**
> (it orders facts, including rows added in the same request).
>
> **ID format:** Deck, fact, card, and **tag** IDs are random **lowercase alphanumeric** strings (no underscores or hyphens). Backend generates: **deck_id** 12 characters; **fact_id**, **card_id**, and **tag_id** 8 characters each. Media IDs (e.g. in `[audio:id]`) are 10 characters. Example IDs in this guide follow these lengths.

---

## API Reference

| Endpoint                                      | Method | Description                                                                                                                                                                                     |
| --------------------------------------------- | ------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `/auth/register`                              | POST   | Register user                                                                                                                                                                                   |
| `/auth/login`                                 | POST   | Login                                                                                                                                                                                           |
| `/auth/logout`                                | POST   | Logout (invalidate token)                                                                                                                                                                       |
| `/auth/forgot-password`                       | POST   | Request password reset (emails a link; see [Forgot Password](#forgot-password))                                                                                                                                       |
| `/auth/reset-password`                        | POST   | Reset password with token                                                                                                                                                                       |
| `/auth/verify-email`                          | POST   | Verify email with token from verification email                                                                                                                                                 |
| `/auth/resend-verification`                   | POST   | Resend verification email (anti-enumeration)                                                                                                                                                    |
| `/api/profile`                                | GET    | Get current user profile                                                                                                                                                                        |
| `/api/profile`                                | DELETE | Delete the authenticated account (body: `password`). Account keys are removed first (gates the JWT), then unpublished source decks and import decks are removed; published source decks are anonymized (owner `deleted`). Failed password attempts: 5 / 15 min. See [Delete Account](#delete-account). |
| `/api/profile/email`                          | PATCH  | Start an email change (body: `email`, `password`); applied when the link mailed to the new address is opened. See [Change Email](#change-email). |
| `/api/profile/display-name`                   | PATCH  | Set or clear the public display name (body: `display_name`). See [Change Display Name](#change-display-name). |
| `/api/decks`                                  | POST   | Create deck. Body: `name`, **`fields`** (≥1 column name, required), **`rate`** (required, 1–1000), optional **`tags`**.                                                                         |
| `/api/decks`                                  | GET    | List all decks                                                                                                                                                                                  |
| `/api/decks/{id}`                             | GET    | Get deck details. Source decks include `visibility`, `published_version`. Import decks include `source_deck_id`, `source_version`, `imported_at`.              |
| `/api/decks/{id}`                             | PATCH  | Update deck. Source: optional `visibility` before first publish. Import: **`rate` only** (not `name`, `fields`, `field_tags`, or `visibility`).                                                              |
| `/api/decks/{id}`                             | DELETE | Delete deck. **409** if source deck has `published_version > 0`. Import decks revoke media grants on delete.                                                                                    |
| `/api/decks/import`                           | POST   | **(Sharing)** Create an import study copy from a published public source deck. Body: `source_deck_id`. **201**.                                                  |
| `/api/field-tags` | GET | List the column tags offered by name. **No login required.** See [Field tag list](#field-tag-list). |
| `/api/decks/catalog`                          | GET    | **(Sharing)** List public published source decks (importable catalog). **No login required.** Query: `limit`, `offset`, optional `query` (name, description, owner, deck tag names). QA-verified decks first, then newest publish first. Import via `POST /api/decks/import` requires JWT. |
| `/api/decks/catalog/{id}`                     | GET    | **(Sharing)** Get one public published source deck by source deck ID (same row shape as list entries). **No login required.** **404** if not importable. |
| `/api/decks/{id}/publish`                     | POST   | **(Sharing)** Author: snapshot working copy into next `published_version`. First publish requires `visibility: "public"`. **200**.                             |
| `/api/decks/{id}/publish-preview`             | GET    | **(Sharing)** Author: diff working copy vs last publish (counts; `?detail=1` for ids/previews). Source decks only. **200**. |
| `/api/decks/{id}/updates`                     | GET    | **(Sharing)** Importer: diff between pinned `source_version` and source’s latest publish (includes overlay/`aligned`/`card_template_changes`). Import deck only. |
| `/api/decks/{id}/sync`                        | POST   | **(Sharing)** Importer: advance pinned snapshot (optional `target_version`, optional per-fact `decisions[]`). Import deck only. **200**. |
| `/api/decks/{id}/contributions/facts/{factId}/edit` | POST | **(Sharing)** Importer: submit current private overlay as `fact_edit`. **201**. See [Import overlays & contributions](#import-overlays--contributions). |
| `/api/decks/{id}/contributions/facts/{factId}/add` | POST | **(Sharing)** Importer: submit a `local_facts` fact as `fact_add`. **201**. |
| `/api/decks/{id}/contributions/facts/{factId}/tags` | POST | **(Sharing)** Importer: submit fact tag add/remove as `fact_tag_update`. **201**. |
| `/api/decks/{id}/contributions/facts/{factId}/templates` | POST | **(Sharing)** Importer: submit a card template as `template_add`. **201**. |
| `/api/decks/{id}/contributions/facts/{factId}/report` | POST | **(Sharing)** Importer: message-only `report` (no accept). **201**. |
| `/api/decks/{id}/contributions/deck-tags`     | POST   | **(Sharing)** Importer: submit deck tag add/remove as `deck_tag_update`. **201**. |
| `/api/decks/{id}/contributions/fields/rename` | POST   | **(Sharing)** Importer: submit same-length `proposed_fields`, and optionally `proposed_field_tags`, as `field_rename`. **201**. |
| `/api/decks/{id}/contributions/description` | POST   | **(Sharing)** Importer: submit `proposed_description` as `description_edit`. **201**. |
| `/api/decks/{id}/contributions/qa-review`     | POST   | **(Sharing)** Importer: ask the author to adopt their QA sign-offs as `qa_review`. **201**. See [QA review request](#qa-review-request). |
| `/api/decks/{id}/contributions`               | GET    | **(Sharing)** Author inbox on **source** deck. Query: `status`, `type`, `reporter`, `fact_id`, `media_type`, `limit`, `offset`. |
| `/api/decks/{id}/contributions/{contributionId}` | PATCH | **(Sharing)** Author: set status `open` / `resolved` / `dismissed`. |
| `/api/contributions/mine` | GET | **(Sharing)** Contributor: your counts by kind across decks and what authors did with your contributions (newest 50). |
| `/api/contributions/mine/seen` | POST | **(Sharing)** Contributor: mark outcomes up to `seen_until` as seen. |
| `/api/decks/{id}/contributions/{contributionId}/accept` | POST | **(Sharing)** Author: accept into working copy (then publish). **200**. |
| `/api/decks/{id}/contributions/{contributionId}/qa-review` | GET | **(Sharing)** Author: live status of each sign-off in a `qa_review`. |
| `/api/decks/{id}/contributions/{contributionId}/media/{attachmentId}` | GET | **(Sharing)** Author: download immutable contribution attachment bytes. |
| `/api/decks/{id}/facts/{operation}`           | POST   | Add facts (operation: `append`, `prepend`, `shuffle`, `spread`). Body: `facts` (required), optional `template`, and optional **`tags`** or **`tag_ids`** per fact item (mutually exclusive per item; `tags` = names auto-created if missing, `tag_ids` = existing IDs). Column labels live on the deck (`PATCH /api/decks/{id}` → `fields`), not on each fact. To add a card for an existing fact, use POST `/api/decks/{id}/card` instead. On **imported** decks: private overlay + `local_facts` (no contribution). |
| `/api/decks/{id}/facts`                       | GET    | List facts (paged): default `limit` **50**, `offset` **0**; max `limit` **200**. Optional `sort`: `id` (default) or `created_at` (oldest first, newest last; ties and facts without `created_at` by id); other values **400**. Optional `preview=true`: the `limit` oldest facts, cheaply. `meta`: `count`, `has_more`, `limit`, `offset`, `sort`, `total`. Facts carry `created_at` (unix microseconds) when created after this field was added. |
| `/api/decks/{id}/facts/ids`                   | GET    | Full list of fact ids (`data.fact_ids`) sorted ascending; **not paged** (`limit` / `offset` ignored). `meta`: `total`. Skips fact bodies and tags, so an id whose fact record is missing or unparseable is still listed. For QA flows that walk facts and fetch each on demand. Optional `unverified_columns=0,2` lists only facts still needing a human sign-off in those columns — see [Quality stats](#quality-stats). |
| `/api/decks/{id}/facts/{factId}`              | GET    | Get a specific fact                                                                                                                                                                             |
| `/api/decks/{id}/facts/{factId}`              | PATCH  | Update a fact’s `entries` only (column names are edited on the deck). On **imported** decks: private overlay only (no contribution).                                                                                                                               |
| `/api/decks/{id}/facts/{factId}`              | DELETE | Delete a fact. On **imported** decks: soft-hide snapshot fact or drop local-only fact (no contribution).                                                                                                                                                       |
| `/api/decks/{id}/facts/{factId}/quality`      | PUT    | Upsert editorial quality scores for a fact (whole record replaced). Deck owner (source or import); import requires pinned snapshot fact. See [7. Quality](#7-quality). |
| `/api/decks/{id}/facts/{factId}/quality`      | GET    | Get a fact's quality record; **404** when none stored.                                                                                                                                          |
| `/api/decks/{id}/facts/{factId}/quality`      | DELETE | Clear a fact's quality record (succeeds even when none stored).                                                                                                                                 |
| `/api/decks/{id}/quality`                     | GET    | **(Quality catalog)** List facts with quality, keeping only matching entries. Query: `max_score`, `entry`, `aspect`, `model`, `limit`, `offset`. `meta`: `effective_score`, `total_entries`, `has_more`, `limit`, `offset` (no `count`/`total`). See [Quality catalog](#quality-catalog). |
| `/api/decks/{id}/quality/stats`               | GET    | Human-verification counts and QA resume cursor. See [Quality stats](#quality-stats). |
| `/api/decks/{id}/card`                        | GET    | Get most urgent card. Optional query: `tag_id` to restrict selection to cards whose facts have this tag in this deck.                                                                        |
| `/api/decks/{id}/card`                        | POST   | Add one card from an existing fact (e.g. reversed). Body: `fact_id`, `template`, optional `operation`.                                                                                          |
| `/api/decks/{id}/card`                        | PATCH  | Update card interval or visibility (by card_id)                                                                                                                                                 |
| `/api/decks/{id}/cards`                       | GET    | Get card stats (`stats` nested, same shape as GET /api/decks/{id}) and the `cards` array. Optional query: `tag_id` to filter cards by fact tag in this deck; `stats_only=true` omits `cards`. |
| `/api/decks/{id}/reviews/by-day`              | GET    | Dense UTC day series of review counts for the last `days` calendar days (default **7**, max **366**). Missing days are `count: 0`. See [Reviews by day](#reviews-by-day). |
| `/api/decks/{id}/cards/{cardId}`              | DELETE | Delete a single card (fact and other cards unchanged)                                                                                                                                           |
| `/api/decks/{id}/postpone`                    | GET, POST | Preview and apply skipping time after a break. See [Postpone reviews](#postpone-reviews). |
| `/api/tags`                                   | POST   | Create a tag (`name`, optional `description`). **201** on success.                                                                                                                              |
| `/api/tags`                                   | GET    | List all tags for the current user. Each tag includes `deck_count`, `fact_count`, `used_on`. Optional query: `used_on=deck` (deck picker, + unused), `used_on=deck&deck_id={id}` (tags on that deck only), or `used_on=fact&deck_id={id}` (fact picker; optional `unused=exclude` / `unused=only`). `used_on=fact` without `deck_id` → **400**. |
| `/api/tags/{tagId}`                           | GET    | Get one tag                                                                                                                                                                                     |
| `/api/tags/{tagId}`                           | PATCH  | Update tag `name` and/or `description` (partial)                                                                                                                                                |
| `/api/tags/{tagId}`                           | DELETE | Delete tag and all deck/fact associations                                                                                                                                                       |
| `/api/tags/{tagId}/facts`                     | GET    | List `{deck_id, fact_id}` pairs for facts tagged with this tag (all your decks)                                                                                                                 |
| `/api/decks/{id}/tags/{tagId}`                | PUT    | Associate an existing tag with a deck (no body)                                                                                                                                                 |
| `/api/decks/{id}/tags/{tagId}`                | DELETE | Remove tag from deck                                                                                                                                                                            |
| `/api/decks/{id}/tags`                        | GET    | List tags on a deck                                                                                                                                                                             |
| `/api/decks/{id}/facts/{factId}/tags/{tagId}` | PUT    | Associate an existing tag with a fact (no body)                                                                                                                                                 |
| `/api/decks/{id}/facts/{factId}/tags/{tagId}` | DELETE | Remove tag from fact                                                                                                                                                                            |
| `/api/decks/{id}/facts/{factId}/tags`         | GET    | List tags on one fact only                                                                                                                                                                      |
| `/api/media`                                  | POST   | Upload media (audio/image)                                                                                                                                                                      |
| `/api/media`                                  | GET    | List user's media (sync manifest)                                                                                                                                                               |
| `/api/media/{id}/meta`                        | GET    | Get media metadata (no file body)                                                                                                                                                               |
| `/api/media/{id}`                             | GET    | Download media file                                                                                                                                                                             |
| `/api/media/{id}`                             | DELETE | Delete media                                                                                                                                                                                    |

---

## 1. Authentication

### Create a User

**Endpoint:** `POST /auth/register`

```json
{
  "email": "swagger@example.com",
  "password": "123456",
  "username": "swagger"
}
```

`username` may only contain letters and numbers of any script, `_` and `-` (**400**); accounts created before this rule
keep theirs. A taken username returns **409**.

Register does not create the account. It emails a verification link, and the account is created when that
link is opened (`POST /auth/verify-email`). In development without `RESEND_API_KEY` (no mailer can deliver the
link), register creates the account right away, already verified. A taken email gets the same **201**
response, and the address owner gets a "You already have a Rete account" email instead. Register sends at most
one email per address per 60 s. This keeps register from revealing which emails have accounts. Clients should
not log in right after register: show "check your email", then log in after verifying. See
[signup-verify-before-create.md](signup-verify-before-create.md).

Optional `"client": "app"` (case-insensitive) marks a request from the mobile app. Its email then links to
`{APP_BASE_URL}/app/verify-email?token=…`, a path the app claims as an app link, so the account is verified in
the app when it is installed. Without it, the link is `{APP_BASE_URL}/verify-email?token=…` and stays on the
web. `POST /auth/resend-verification` and `PATCH /api/profile/email` accept the same field.

Optional `"send_code": true` adds a 6-digit code to the email, and `signup_id` to the response `data`. Send both to
[Verify Email](#verify-email) to create the account without opening the link. A taken email gets a `signup_id` too,
which no code matches. With `send_code`, a repeat inside the 60 s returns **429** instead of a **201** that sends
nothing, and an email that cannot be sent returns **500** `Error creating user`. To send a new code, register again;
only the new `signup_id` works with it. `signup_id` is absent when the account was created right away (development
without a mailer).

Optional `"language"` sets the language of the email: `en`, `zh` or `ja`, with or without a region (`zh-CN`). It is
saved with the account. `POST /auth/forgot-password`, `POST /auth/resend-verification` and
`PATCH /api/profile/email` accept the same field, for that email only. Without it, or with another language, emails
use the saved language, then English. The account-exists email uses its owner's saved language first.

### Login

**Endpoint:** `POST /auth/login`

`username` accepts a username or the account's email address (case-insensitive). Usernames cannot contain
`@`, so input containing `@` is looked up as an email. Unknown accounts and wrong passwords both return the
same **401** `Invalid credentials`, after the same bcrypt work.

```json
{
  "password": "123456",
  "username": "swagger"
}
```

**Response:**

```json
{
  "data": {
    "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
  },
  "meta": {
    "expires": "2026-02-14T05:05:20Z"
  }
}
```

### Authorize

Send the token from the login response on every `/api/*` request, except the public catalog list and detail
(`GET /api/decks/catalog`, `GET /api/decks/catalog/{id}`), which work without a token:

```http
Authorization: Bearer <token>
```

### Logout

**Endpoint:** `POST /auth/logout`

Requires the `Authorization: Bearer <token>` header. Invalidates the token so it can no longer be used.

**Response:**

```json
{
  "data": {
    "msg": "Logged out successfully"
  },
  "meta": null
}
```

### Forgot Password

**Endpoint:** `POST /auth/forgot-password`

```json
{
  "email": "swagger@example.com",
  "language": "zh"
}
```

`language` is optional; see [Create a User](#create-a-user).

**Response (production / Resend configured):**

```json
{
  "data": {
    "msg": "If the email exists, a reset link has been sent"
  },
  "meta": null
}
```

**Response (development without `RESEND_API_KEY` only):**

```json
{
  "data": {
    "reset_token": "a3f8b2c1d4e5f6..."
  },
  "meta": {
    "expires_in": "15m0s"
  }
}
```

> The reset token expires after 15 minutes. With Resend configured, the link is emailed from `noreply@retentio.app` and `reset_token` is **not** returned in the body. See [`docs/email-resend.md`](email-resend.md).

### Reset Password

**Endpoint:** `POST /auth/reset-password`

```json
{
  "token": "a3f8b2c1d4e5f6...",
  "new_password": "mynewpassword"
}
```

**Response:**

```json
{
  "data": {
    "msg": "Password reset successfully"
  },
  "meta": null
}
```

> After resetting, log in with your new password. The reset token is single-use and cannot be reused.
> The reset link proves the user owns the inbox, so a successful reset also marks the email verified. A link mailed
> to an address the account no longer uses returns **400** `Invalid or expired reset token`.

### Verify Email

**Endpoint:** `POST /auth/verify-email`

```json
{
  "token": "a3f8b2c1d4e5f6..."
}
```

**Response:**

```json
{
  "data": {
    "msg": "Email verified successfully"
  },
  "meta": null
}
```

To verify a sign-up by its emailed code instead, send the `signup_id` from register:

```json
{
  "signup_id": "9c41d07be2a8...",
  "code": "012345"
}
```

The response is the same. A code lasts 15 minutes and works once. A wrong or expired code returns **400**
`Invalid or expired code`. After 5 attempts for one `signup_id`, or 50 for one email within an hour, codes return
**429** while the link still works; a new code gets 5 new attempts.

A token from a register email creates the account (verified); a token from an email-change email applies the
change. If another sign-up claimed the username or email
first, it returns **409** `Username already exists; sign up again with another username` or **409**
`An account with this email already exists`.

> Soft verification: login and most routes work before verify. Publishing and submitting contributions return
> **403** with `"code": "email_not_verified"` until the email is verified (see
> [Email verification required](#email-verification-required)). Registration sends a verification email when Resend
> is configured; with `ENV=development` and no `RESEND_API_KEY`, new accounts are created already verified.
> A link mailed to an address the account no longer uses (see [Change Email](#change-email)) returns **400**
> `Invalid or expired verification token`.

### Resend Verification

**Endpoint:** `POST /auth/resend-verification`

```json
{
  "email": "swagger@example.com",
  "client": "app",
  "language": "zh"
}
```

`client` and `language` are optional; see [Create a User](#create-a-user).

**Response:**

```json
{
  "data": {
    "msg": "If the email exists and is unverified, a verification link has been sent"
  },
  "meta": null
}
```

> Always returns **200** (anti-enumeration). Rate-limited per email (~60s).

### Change Email

**Endpoint:** `PATCH /api/profile/email`

Requires the `Authorization: Bearer <token>` header. Lets a user fix a mistyped address while logged in.

```json
{
  "email": "new@example.com",
  "password": "123456",
  "client": "app",
  "language": "zh"
}
```

`client` and `language` are optional; see [Create a User](#create-a-user).

**Response:**

```json
{
  "data": {
    "username": "swagger",
    "email": "old@example.com",
    "email_verified": true,
    "pending_email": "new@example.com"
  },
  "meta": null
}
```

- The email is trimmed and lowercased. Nothing changes yet: `email` and `email_verified` are the current values.
- A confirmation link is mailed to the new address. Opening it (`POST /auth/verify-email`) switches the account to
  the new address, already verified; verify and reset links mailed to the old address then stop working. If
  another account claimed the address first, verify returns **409** `An account with this email already exists`.
- Only the latest request's link works: a new request, a password reset or another email change makes older links
  return **400** `Invalid or expired verification token`.
- A taken address gets the same **200** response; its owner is emailed "You already have a Rete account" instead.
  Register and email change share one limit of one email per address per ~60s.
- Failed password confirmations share the [Delete Account](#delete-account) limit: **5 attempts / 15 minutes** per
  username → **429** `Too many attempts. Try again later.`
- **400** when the new email equals the current one.

### Change Display Name

**Endpoint:** `PATCH /api/profile/display-name`

Requires the `Authorization: Bearer <token>` header. Sets the public name shown instead of the username (catalog
owner, contributor credits, contribution inbox). `GET /api/profile` returns it as `display_name` (`""` when unset).

```json
{
  "display_name": "Alice Tanaka"
}
```

**Response:**

```json
{
  "data": {
    "username": "user8k2m4x9q1z",
    "display_name": "Alice Tanaka"
  },
  "meta": {
    "msg": "Display name updated"
  }
}
```

- Trimmed, then 2–32 characters; spaces are allowed inside. Other whitespace, control and invisible format
  characters (zero-width, bidi), and a leading `@` are not.
  An empty `display_name` clears it, and clients show the username again.
- Unique without case. **409** `Display name is already taken` when another user has it as a display name or a
  username, or it is `deleted` or looks like a generated username (`user` + 10 lowercase letters or digits). Your own
  username, in any case, is allowed.
- Register refuses a username that is someone's display name (**409** `Username already exists`). Deleting the
  account frees the name.
- Replacing or clearing a display name starts a 7-day cooldown. Until it ends, another change gets **429**
  `Display name can be changed once every 7 days`, with a `Retry-After` header (seconds). Setting the first name,
  re-saving the same name and changing only its case are always allowed and start no cooldown; setting a name again
  after clearing it waits for the cooldown.

### Delete Account

**Endpoint:** `DELETE /api/profile`

Requires the `Authorization: Bearer <token>` header. Permanently deletes the authenticated user's account after password confirmation. Use this for in-app account deletion (e.g. Apple App Store guideline 5.1.1(v)).

```json
{
  "password": "123456"
}
```

**Response:**

```json
{
  "data": {
    "msg": "Account deleted successfully",
    "username": "swagger",
    "deleted_decks": 3,
    "anonymized_published_decks": 1
  },
  "meta": null
}
```

What the server does on success:

- Deletes the account keys first (`user:{username}`, email index, display name index, verify cooldown, delete-attempt counter). `JwtAuthMiddleware` checks user-key existence, so this immediately gates the account even if later content cleanup fails.
- Deletes all **import** decks and all **unpublished** source decks (`published_version == 0`) owned by the user, including their facts, cards, tag associations, and user-owned media.
- **Anonymizes published source decks** (`published_version > 0`): the deck, its snapshots, and catalog listing are kept, but `owner` is set to `deleted` and the deck is removed from the user's deck set. Importers continue studying their pinned snapshots. Media still referenced by an anonymized deck is re-owned by `deleted` rather than deleted.
- Removes leftover tags, the user media index, and daily counters.
- Blacklists the current JWT (same mechanism as [Logout](#logout)), so the token can no longer be used.

Notes:

- Not idempotent: a second call with the same token returns **401** (token blacklisted / user gone).
- Failed password confirmations are rate-limited per username: **5 attempts / 15 minutes** → **429** `Too many delete attempts. Try again later.` (correct password is also blocked while the window is open). The counter is shared with [Change Email](#change-email).
- If content purge fails after account keys are removed (**500**), the account stays gated and the token is blacklisted; the client cannot retry. Orphaned decks/media may remain until an ops reconciliation job (not part of this API) cleans up decks whose `owner` has no `user:{username}` key. Prefer orphaned content over a live account with decks already gone.
- `deleted` is a reserved username and cannot be registered.
- The same email or username can be registered again afterward; anonymized published decks are **not** reattached to the new account.

---

## 1.1 User Profile

**Endpoint:** `GET /api/profile`

Requires the `Authorization: Bearer <token>` header. Returns the current user's profile (username, email,
`email_verified`, `display_name`).

---

## 2. Decks

### Deck, facts, and cards (relationship)

A **deck** is the study container: metadata (`name`, `fields`, `rate`, owner) plus two membership lists — which **facts** belong to the deck and which **cards** you review. **Facts** hold the vocabulary content (`entries`: text and optional media ids). **Cards** are the schedulable review units: each card points at one fact via `fact_id` and stores a **template** (which entry indices are front vs back) plus spaced-repetition state (`due_date`, `last_review`, `hidden`).

Column labels (`English`, `Japanese`, …) live on the **deck** only (`fields`). Facts do not store column names; entry index `0` is the first column, `1` the second, and so on.

| Concept | Role | Typical API |
|--------|------|-------------|
| **Deck** | Container + column schema + daily `rate` | `POST/GET/PATCH/DELETE /api/decks/{id}` |
| **Fact** | Immutable-ish content you learn (entries) | `POST …/facts/{operation}`, `GET/PATCH/DELETE …/facts/{factId}` |
| **Card** | One reviewable direction/layout for a fact | Created with facts (default template) or `POST …/card`; reviewed via `GET/PATCH …/card` |

#### Cardinality

- One deck → many facts (set membership).
- One deck → many cards (set membership).
- One fact in a deck → **one or more** cards (default: one card; **sibling** cards = same fact, different `template`, e.g. reversed).
- One card → exactly one `fact_id` (must stay in the deck’s fact set).

#### Lifecycle (source deck)

1. Create deck → empty fact/card sets.
2. Add facts → new `fact:{id}` rows + new card(s) per fact + `SADD` into deck sets.
3. Study → `GET …/card` picks the most urgent card in the deck; response joins card + fact + template.
4. Delete fact → removes that fact and **all** cards in the deck that reference it.
5. Delete card → removes only that card; fact and other cards for the same fact remain.

**Imported decks ([sharing](#deck-sharing-overview)):** facts resolve from the pinned snapshot with optional private **overlays**; deck metadata is mostly snapshot-driven — importers may **`PATCH` only `rate`** on the import deck (name/fields follow snapshot). The importer still owns a **separate card set** with full card `PATCH` / hide / delete behavior. Tags on import decks are importer-scoped labels — see [§4 Tags](#4-tags).

---

### Create a Deck

**Endpoint:** `POST /api/decks`

```json
{
  "fields": ["English", "Japanese"],
  "name": "English Japanese IELTS Deck",
  "description": "Core vocabulary for IELTS speaking practice",
  "rate": 20,
  "tags": ["IELTS", "vocabulary"]
}
```

Optional **`description`** — short summary for you (and, after publish, for catalog importers). Max **500** characters; omit or `""` for none. Invalid control characters → **400**.

#### Optional tags (on create)

The request may include optional deck tags in **one** of two forms (not both):

| Field | Type | Use when |
|-------|------|----------|
| **`tags`** | tag **names** (`string[]`) | Bulk import / scripts — missing names are auto-created |
| **`tag_ids`** | existing tag **IDs** (`string[]`) | TagPicker UI — tags must already exist (`POST /api/tags`) |

Omit both fields or use `[]` for an untagged deck. Sending **`tags` and `tag_ids` together** → **400** `provide either tags or tag_ids, not both`.

##### `tags` (names)

| Behavior | Detail |
|----------|--------|
| **Validation** | Same name rules as [`POST /api/tags`](#create-a-tag). Invalid names → **400**. |
| **Reuse** | Existing user tags (by normalized name) are reused. |
| **Create** | Missing names are auto-created; counts toward **1000 tags per user**. |
| **Dedup** | Duplicate names in the same request (e.g. `"Noun"` and `" noun "`) collapse to one association. |

##### `tag_ids` (existing IDs)

| Behavior | Detail |
|----------|--------|
| **Validation** | Each id must be non-empty; unknown id → **404** `tag not found`. |
| **Ownership** | Tag must belong to the current user. |
| **Create** | Never auto-creates tags. |
| **Dedup** | Duplicate ids in the same request collapse to one association. |

##### Both forms

| Behavior | Detail |
|----------|--------|
| **Limit** | At most **100** distinct tags on the deck after resolution → **400** `maximum tags per deck reached`. |
| **Storage** | Tags are not stored in deck JSON; use [`GET /api/decks/{id}/tags`](#list-tags-on-a-deck) after create. |
| **Create response** | Returns only `deck_id` — not tag objects. |

> **Understanding `rate`:**
>
> Rate controls how many **new cards are introduced per day**. The system spaces out new cards evenly throughout the day:
>
> - `gap = 86400 seconds (1 day) / rate`
> - Example: `rate: 20` → new card every **72 minutes** (86400 / 20 = 4320 seconds)
> - Example: `rate: 10` → new card every **144 minutes** (86400 / 10 = 8640 seconds)
>
> A higher rate means more new cards per day; a lower rate provides a gentler learning pace.

**Response:**

```json
{
  "data": {
    "deck_id": "a1b2c3d4e5f6"
  },
  "meta": {
    "msg": "Deck created successfully"
  }
}
```

> 📝 Save the `deck_id` - you'll need it for the next steps.
> **`fields`:** Required — at least one column name (same order as `entries` indices when studying). Empty array → **400** `fields must contain at least one column name`.
> **`field_tags`:** Optional — one match tag per column, in the same order as `fields` (for example `["ja", "en"]`). Two cells share verified audio only when their text and their tag are identical, so use a tag to keep apart texts that look alike, such as a language (`ja`, `zh-tw`) or a dialect. An empty string leaves that column untagged; untagged columns match each other as before, and never match a tagged one. Tags are trimmed and lowercased; each must be empty or 1–32 letters, digits, or inner hyphens. A length other than `fields` or an invalid tag → **400**. Unlike deck and fact `tags`, these are plain strings with no IDs, and a misspelled tag silently stops matches.
> **`rate`:** Required — integer 1–1000. Omitted → **400**.
> To rename columns on a **source** deck later, **`PATCH /api/decks/{id}`** with a non-empty `fields` array that **replaces** the list. A PATCH only relabels columns: facts keep their `entries`, so a column's tag stays with its position and its data. Omitting `field_tags` keeps the tags; send `field_tags` to change them.
> **Why no template on deck?** Templates are not stored on the deck. When you add facts, you can pass an optional `template` (see [Add Facts](#add-facts)). By default you get **one card per fact** (front = first entry, back = rest). To get **sibling cards** (multiple cards from the same fact), send a 3D template—see below.

---

### Get a Single Deck

**Endpoint:** `GET /api/decks/{id}`

**Parameters:**

- `id`: `a1b2c3d4e5f6` (your deck ID)
- `utc_offset` (query, optional): time zone for `stats.total_reviews_today`, see [Reviews by day](#reviews-by-day)

**Response:**

```json
{
  "data": {
    "id": "a1b2c3d4e5f6",
    "name": "English Japanese IELTS Deck",
    "description": "Core vocabulary for IELTS speaking practice",
    "owner": "swagger",
    "fields": ["English", "Japanese"],
    "rate": 20,
    "stats": {
      "cards_count": 0,
      "facts_count": 0,
      "unseen_cards": 0,
      "reviewed_cards": 0,
      "remembered_cards": 0,
      "due_cards": 0,
      "hidden_cards": 0,
      "new_cards_today": 0,
      "last_reviewed_at": 0,
      "total_reviews": 0,
      "total_reviews_today": 0
    },
    "created_at": "2026-02-08T12:00:00Z",
    "updated_at": "2026-02-08T12:00:00Z",
    "visibility": "public",
    "published_version": 2
  },
  "meta": {
    "msg": "Deck retrieved successfully"
  }
}
```

**Source deck (author)** — optional fields when you own the canonical deck:

| Field | Description |
| ----- | ----------- |
| `visibility` | `private` (default) or `public`. Who may import once published. |
| `published_version` | Latest published snapshot version. `0` = never published. |
| `description` | Optional blurb (omitted when empty). On import decks, pinned from the source snapshot (updated on sync). |
| `field_tags`  | Column match tags, one per column in `fields` order (omitted when no column is tagged). Also returned by the deck list. |

**Import deck (subscriber)** — optional fields when `source_deck_id` is set:

| Field | Description |
| ----- | ----------- |
| `source_deck_id` | Author’s source deck ID (12 characters). |
| `source_version` | Pinned snapshot version for fact/media reads. |
| `imported_at` | ISO 8601 timestamp when the import was created. |
| `field_tags` | The author’s column tags from the pinned published version (omitted when none). Read-only; a newer tag arrives with a sync. |

### List All Decks

**Endpoint:** `GET /api/decks`

**Query (optional):** `utc_offset` — time zone for `stats.total_reviews_today`, see [Reviews by day](#reviews-by-day).

**Response:**

```json
{
  "data": {
    "decks": [
      {
        "id": "a1b2c3d4e5f6",
        "name": "English Japanese IELTS Deck",
        "owner": "swagger",
        "fields": ["English", "Japanese"],
        "rate": 20,
        "stats": {
          "cards_count": 0,
          "facts_count": 0,
          "unseen_cards": 0,
          "reviewed_cards": 0,
          "remembered_cards": 0,
          "due_cards": 0,
          "hidden_cards": 0,
          "new_cards_today": 0,
          "last_reviewed_at": 0,
          "total_reviews": 0,
          "total_reviews_today": 0
        },
        "qa_verified": false,
        "created_at": "2026-02-08T12:00:00Z",
        "updated_at": "2026-02-08T12:00:00Z"
      }
    ]
  },
  "meta": {
    "total": "1",
    "msg": "All Decks associated with this user retrieved successfully"
  }
}
```

> **Understanding `meta` in GetDecks:**
>
> | Field   | Description                                     |
> | ------- | ----------------------------------------------- |
> | `total` | Total number of decks owned by the current user |
> | `msg`   | Status message                                  |

<!-- -->

> **Understanding `stats`:**
>
> | Field              | Description                                                      |
> | ------------------ | ---------------------------------------------------------------- |
> | `cards_count`      | Total number of cards in the deck                                |
> | `facts_count`      | Total number of facts in the deck                                |
> | `unseen_cards`     | New cards that have never been reviewed                          |
> | `reviewed_cards`   | Cards that have been studied at least once                       |
> | `remembered_cards` | Cards that are hidden or have an interval of at least 28 days    |
> | `due_cards`        | Cards currently due for review (due_date <= now)                 |
> | `hidden_cards`     | Cards hidden from review by the user                             |
> | `new_cards_today`  | Cards that were added today (since midnight)                     |
> | `last_reviewed_at` | Unix timestamp of the most recent review (`0` if never reviewed) |
> | `total_reviews`    | Card reviews done on this deck, all time                         |
> | `total_reviews_today` | Card reviews done on this deck since midnight                 |
>
> Unlike the card counts above, `total_reviews` / `total_reviews_today` count **review actions**: each interval update via `PATCH /api/decks/{id}/card` adds one. Hiding a card is not a review, and the counters start at `0` for decks reviewed before this was added. They are always deck-wide, even when `tag_id` narrows the other stats.
>
> `remembered_cards` is a subset of `reviewed_cards`; the interval is `due_date - last_review`, and an overdue card still counts. Cards still being learned: `reviewed_cards - remembered_cards`.
>
> `new_cards_today` uses midnight **UTC**. `total_reviews_today` also does, unless `utc_offset` is set (see [Reviews by day](#reviews-by-day)). Per-day review buckets live in `deck:{id}:reviews_by_day`; read a dense series via [Reviews by day](#reviews-by-day) (`GET /api/decks/{id}/reviews/by-day?days=7`).
>
> **`qa_verified`** is `true` when the deck has at least one text/audio aspect and every one is human-verified by a
> trusted signer — the owner, plus the source author on imports (an import's local facts are not counted). Cached
> for up to 10 minutes; quality writes, fact add/edit/delete, and sync refresh it immediately.
>
> Stats are computed on-the-fly. For a freshly created empty deck,
> all values are `0`. After adding facts, `cards_count` and
> `unseen_cards` will increase. As you review cards,
> `reviewed_cards` grows and `unseen_cards` decreases.
>
> By default you get **one card per fact** (see [Template: default and sibling cards](#template-default-and-sibling-cards)). To add another card for a fact (e.g. reversed), use `POST /api/decks/{id}/card` with body `{"fact_id": "<factId>", "template": [[1], [0]]}`. The backend returns 400 if that template already exists for the fact.
>
> To calculate a progress percentage on the client side: `reviewed_cards / cards_count * 100`.
>
> List entries use the same optional sharing fields as [Get a Single Deck](#get-a-single-deck) (`visibility` / `published_version` on source decks; `source_deck_id` / `source_version` / `imported_at` on imports).

### Update a Deck

**Endpoint:** `PATCH /api/decks/{id}`

**Parameters:**

- `id`: `a1b2c3d4e5f6` (your deck ID)

**Request Body:**

```json
{
  "name": "Updated Deck Name",
  "description": "Updated summary for catalog and importers",
  "fields": ["English", "Japanese"],
  "rate": 30,
  "visibility": "public"
}
```

> **Source decks:** all keys except `name` are optional. **`description`** may be set or cleared (`""`); max **500** characters. Changing only the description requires a subsequent **`POST /publish`** to appear in the catalog snapshot. **`name`** is required on every request.
> **`visibility`** (`private` \| `public`) applies to **source decks only**, and only while `published_version == 0`. After the first successful publish, visibility is **immutable** (omit the field or repeat the current value → **400** if you send a different value).
> If **`fields`** is sent as a **non-empty** array on a source deck, it **replaces** the deck’s column-name list (any length ≥ 1). Omit `fields` or send an empty array to leave column names unchanged.
> **`field_tags`** (source decks only) sets the column match tags, one per column. Omit it to keep the tags; send `[]` to clear them. If `fields` changes length on a tagged deck, send `field_tags` in the same request, otherwise → **400** `field_tags must have one entry per column`. Retagging moves the deck's cells to their new keys in the shared-content index; send **`POST /publish`** afterwards so published snapshots carry the new tags.
> **`rate`** must be between 1 and 1000 when provided.
>
> **Imported decks** (`source_deck_id` set): only **`rate`** may change. **`rate`** is **required** on every PATCH (e.g. `{ "rate": 30 }` only). Do **not** send **`name`**, **`description`**, or **`fields`** (even unchanged values) → **400** `cannot change name on an imported deck` / `cannot change description on an imported deck` / `cannot change fields on an imported deck`. Non-empty **`visibility`** → **400**. Deck title, description, and column schema follow the pinned snapshot and are refreshed from the author on [sync](#sync-an-imported-deck).

When **`rate`** is present and **differs** from the stored deck rate, the server applies a **gap-only restagger** to **unseen** cards (`DueDate - LastReview == 1`): unseen rows are ordered by **introduction queue** (`DueDate` ascending, then `card_id`); the **first** in that order (earliest due) keeps its timestamps; each following unseen gets `DueDate` spaced by **`86400 / new_rate`** seconds from the previous unseen’s `DueDate` (same gap definition as new-card introduction). **Seen** cards are unchanged. Deck JSON and card keys are updated in **one** Redis transaction. If `rate` is omitted or unchanged, card timestamps are not rewritten.

See [done-rate-change-update.md](done-rate-change-update.md) for the full design.

**Response:**

```json
{
  "data": {
    "deck_id": "a1b2c3d4e5f6"
  },
  "meta": {
    "msg": "Deck updated successfully",
    "updated_at": "2026-02-08T13:00:00Z"
  }
}
```

### Delete a Deck

**Endpoint:** `DELETE /api/decks/{id}`

**Parameters:**

- `id`: `a1b2c3d4e5f6` (your deck ID)

> This permanently deletes the deck and all its associated facts and cards (importer-owned keys only for import decks; versioned snapshots and the author’s working copy are not removed).

| Deck kind | Delete behavior |
| --------- | ---------------- |
| **Source** with `published_version == 0` | Allowed (**200**). |
| **Source** with `published_version > 0` | **409** — `published decks cannot be deleted`. |
| **Import** | Allowed (**200**). |

**Response:**

```json
{
  "data": {
    "deck_id": "a1b2c3d4e5f6"
  },
  "meta": {
    "msg": "Deck deleted successfully"
  }
}
```

### Postpone reviews

After a break, move the schedule later, as if some of the time had not passed. Intervals and `rate` do not change, and there is no undo. Full design: [WIP-postpone-reviews.md](WIP-postpone-reviews.md).

#### Preview

**Endpoint:** `GET /api/decks/{id}/postpone`

```json
{
  "data": {
    "latest_review": 1765360800,
    "queue_start": 1765368000,
    "step_hours": 1,
    "break_steps": 2,
    "max_steps": 2,
    "options": [
      { "due_reviews": 675, "due_new": 41, "oldest_due_days": 12 },
      { "due_reviews": 642, "due_new": 31, "oldest_due_days": 12 },
      { "due_reviews": 610, "due_new": 21, "oldest_due_days": 11 }
    ]
  },
  "meta": { "msg": "ok" }
}
```

- Time is skipped in steps of `step_hours` hours. `options[s]` describes the deck after skipping `s` steps, for `s` from 0 to `max_steps`. Hidden cards are not counted.
- `due_reviews` counts the due seen cards and `due_new` the due unseen cards.
- `oldest_due_days` is how late the oldest due seen card is, in whole days, or `null` when none is due.
- `latest_review` (Unix seconds) is the last review in the deck, or `null` when it was never reviewed. Such a deck has nothing to skip: `max_steps` is 0.
- `queue_start` (Unix seconds) is the earliest due date of the visible unseen cards, or `null` without one.
- `break_steps` is the number of full steps since `latest_review`. Skipping that many removes the whole break.
- `max_steps` equals `break_steps`: no more than the break can be skipped.

#### Apply

**Endpoint:** `POST /api/decks/{id}/postpone`

```json
{ "steps": 2, "latest_review": 1765360800, "queue_start": 1765368000 }
```

- `steps`: whole number from 1 to `max_steps`. More is still accepted from older app versions, up to where about a day's worth, `rate`, stays due; it needs `queue_start` when seen cards cannot move as far.
- `latest_review`: the value from the preview. If the deck was reviewed or postponed since, the server answers **409** and changes nothing, so a retry never skips the same time twice. Older app versions leave it out for a deck that was never reviewed, and then `queue_start` is required.
- `queue_start` (optional): the value from the preview, checked in the same way. Not checked with `postponed_at`, since a fact added later may have rescheduled the unseen cards.
- `postponed_at` (optional, Unix seconds): when the user skipped, for a request that was queued offline. The cards move, and `max_steps` is computed, as of that time; new cards added later do not move. A future value is replaced by the server time; a value not after `latest_review` gives **400**. Default: the server time.

```json
{
  "data": { "steps": 2, "now": 1765540800 },
  "meta": { "msg": "Reviews postponed successfully" }
}
```

- `now` (Unix seconds) is the time the cards were moved at: `postponed_at` if it was used, otherwise the server time, so a client can move its local copy the same way.

[Get Next Urgent Card](#get-next-urgent-card) tells clients when to offer this, in `meta.postpone_suggested`.

#### New cards that pile up

At most one day's worth of unseen cards, `rate`, stays due. When more are, the server moves all unseen cards of the deck later by the fewest whole hours that leave at most `rate` due, in their order and with their spacing. Seen cards do not move. There is no endpoint for it: it happens in [Get Next Urgent Card](#get-next-urgent-card), and before the first review of an unseen card is saved, as of its `last_review` and without the cards created after it. Because the cards move by whole hours, more than `rate` can stay due for up to an hour when the whole queue fell due within the last one.

---

## Deck sharing (overview)

User-to-user deck sharing lets an **author** publish versioned snapshots of a deck so other users can **import** a personal study copy. Each import is a **new deck** owned by the importer with its own cards and scheduling; facts resolve through pinned snapshot versions with optional private **overlays**. Explicit **contributions** send proposals to the author — see [Import overlays & contributions](#import-overlays--contributions) and [import-local-overlays-contributions.md](import-local-overlays-contributions.md).

See [deck-sharing-feature.md](deck-sharing-feature.md) for the full design.

### Concepts

| Term | Meaning |
| ---- | ------- |
| **Source deck** | Author’s working copy (`source_deck_id` empty). Full fact/media CRUD. |
| **Publish** | Snapshot working copy → immutable `v1`, `v2`, … (`published_version`). |
| **Import deck** | New deck owned by importer; `source_deck_id` + pinned `source_version`. |
| **Working copy** | Live `fact:{id}` / `media:{id}` — visible to author only until published. |
| **Snapshot** | `deck:{src}:snapshot:v{N}` manifest + versioned `fact:{id}:v{N}` / `media:{id}:v{N}`. |

**Rules:**

- First publish must use **`visibility: "public"`** (imports require a public, published source).
- After first publish, **visibility cannot change** and the **source deck cannot be deleted** (**409**).
- Author edits to the working copy are **invisible** to importers until the author publishes again.
- Importers **opt in** to updates via `GET …/updates` + `POST …/sync` (no auto-sync).
- Republish uses **copy-on-write**: only facts/media whose content changed get a new version in the manifest; unchanged rows reuse prior versions (so update diffs list only real changes).

Most sharing routes require **`Authorization: Bearer <token>`** (same as other `/api` routes). **`GET /api/decks/catalog`** and **`GET /api/decks/catalog/{id}`** are exceptions: anyone may browse the catalog without logging in; [import](#import-a-published-deck) still requires a valid JWT.

---

### Field tag list

**Endpoint:** `GET /api/field-tags`

**Who:** Anyone (no `Authorization` header required).

**Purpose:** The column tags (`field_tags`) offered by name, so clients and a future search agree on what a tag means. `kind` says what a tag describes; every entry is currently a `language`, ordered by number of native speakers, and clients should skip kinds they do not know. `en`, `zh` and `ja` are the name in that app language; `native` is the name its speakers use. Mandarin has one tag per script (`zh-cn`, `zh-tw`). A column may also carry a tag that is not listed.

```json
{
  "data": {
    "field_tags": [
      { "tag": "ja", "kind": "language", "en": "Japanese", "zh": "日语", "ja": "日本語", "native": "日本語" }
    ]
  },
  "meta": { "msg": "ok" }
}
```

---

### Deck catalog

**Endpoint:** `GET /api/decks/catalog`

**Who:** Anyone (no `Authorization` header required). Log in to [import](#import-a-published-deck) a deck from the catalog.

**Purpose:** Browse **importable** source decks — public, published, not import rows — before calling [Import a published deck](#import-a-published-deck). Results are ordered **QA-verified decks first** (`qa_verified`), then **newest publish first** within each group (Redis `catalog:decks` ZSET, updated on each successful publish).

**Query parameters:**

| Parameter | Default | Description |
| --------- | ------- | ----------- |
| `limit` | `50` | Page size (max **200**). |
| `offset` | `0` | Number of matching rows to skip. |
| `query` | *(empty)* | Optional case-insensitive substring filter on **deck name**, **description**, **owner username**, or **deck tag names** from the latest snapshot. |

Example: `GET /api/decks/catalog?limit=20&offset=0&query=JLPT`

**Success (200):**

```json
{
  "data": {
    "decks": [
      {
        "id": "a1b2c3d4e5f6",
        "name": "JLPT N5 Core",
        "description": "Core vocabulary for JLPT N5",
        "owner": "alice",
        "fields": ["English", "Japanese"],
        "published_version": 3,
        "fact_count": 120,
        "card_count": 240,
        "deck_tag_names": ["JLPT N5", "verbs"],
        "published_at": "2026-05-22T12:00:00Z",
        "qa_verified": true,
        "import_count": 42,
        "importer_count": 37
      }
    ]
  },
  "meta": {
    "msg": "ok",
    "count": "1",
    "total": "1",
    "limit": "50",
    "offset": "0",
    "has_more": "false"
  }
}
```

| Field | Meaning |
| ----- | ------- |
| `id` | Source deck ID — pass as `source_deck_id` to `POST /api/decks/import`. |
| `name`, `description`, `fields` | From the latest published snapshot manifest (`description` omitted when empty). |
| `owner` | Author username. |
| `owner_display_name` | Display name the author chose (omitted when unset); show it instead of `owner`. |
| `published_version` | Latest published snapshot version on the source. |
| `fact_count` | Number of facts in that snapshot. |
| `card_count` | Cards in that snapshot: one per stored card template of each fact, or one for a fact without templates. An import can create fewer if a template no longer fits its fact. |
| `deck_tag_names` | Tag names on the deck in that snapshot (omitted when empty). |
| `published_at` | UTC timestamp when that snapshot was created. |
| `import_count` | Total successful imports, all time. Not decremented when an import deck is deleted, so re-imports count again. |
| `importer_count` | Users who currently hold an import of this deck (drops when an importer deletes the import or the account). |

**Inclusion rules** (same as import eligibility):

- Source deck only (`source_deck_id` empty).
- `visibility` is **`public`**.
- `published_version > 0`.

Unpublished or non-public decks do not appear. Private decks never appear even if published.

**Errors:**

| Status | Typical cause |
| ------ | ------------- |
| **500** | Server error listing catalog (`Error listing catalog decks`). |

#### Get one catalog deck

**Endpoint:** `GET /api/decks/catalog/{id}`

**Who:** Anyone (no `Authorization` header required).

**Purpose:** Load **one** importable catalog row by **source deck ID** — same fields as a list entry (`id`, `name`, `description`, `owner`, `fields`, `published_version`, `fact_count`, `card_count`, `deck_tag_names`, `published_at`, `qa_verified`, `import_count`, `importer_count`). Use for catalog detail pages or direct links without paging the full list.

**Path parameter:** `{id}` — source deck ID (same value as `source_deck_id` for `POST /api/decks/import`).

Example: `GET /api/decks/catalog/a1b2c3d4e5f6`

**Success (200):**

```json
{
  "data": {
    "id": "a1b2c3d4e5f6",
    "name": "JLPT N5 Core",
    "description": "Core vocabulary for JLPT N5",
    "owner": "alice",
    "owner_display_name": "Alice Tanaka",
    "fields": ["English", "Japanese"],
    "published_version": 3,
    "fact_count": 120,
    "card_count": 240,
    "deck_tag_names": ["JLPT N5", "verbs"],
    "published_at": "2026-05-22T12:00:00Z",
    "qa_verified": true,
    "import_count": 42,
    "importer_count": 37,
    "contributors": ["carol", "bob"],
    "contributor_count": 2,
    "contributor_counts": {
      "carol": { "total": 3, "new_clips": 2, "text_edits": 1 },
      "bob": { "total": 1, "qa_reviews": 1, "qa_facts": 12 }
    },
    "contributor_display_names": { "carol": "Carol M." }
  },
  "meta": {
    "msg": "ok"
  }
}
```

**`contributors`** (detail only) lists up to 10 importers whose contributions the author **accepted** (any type: edits, new facts, tags, QA reviews) or whose reports the author **resolved**, most accepted contributions first, then by name; **`contributor_count`** is the full number of people. **`contributor_counts`** maps each listed name to its accepted contributions by kind: **`total`** counts every accepted contribution once (even if accepted again); **`new_clips`** (an edit that adds a clip to an entry that had none, or a new fact with audio), **`replaced_clips`** (an edit that swaps an existing clip), **`text_edits`** (an edit that changes text), **`new_facts`** (new facts), **`qa_reviews`** (QA reviews), **`qa_facts`** (facts the author signed when accepting those QA reviews, so one review covering 400 facts adds 1 to `qa_reviews` and 400 here; a fact signed again in a later review, after it changed, counts again; reviews accepted before this kind existed are not counted), **`reports`** (reports the author marked `resolved`, i.e. fixed; dismissed reports earn nothing) and **`other`** (tags, field names, description, templates, and edits that only change images/video or remove a clip) say what it changed, so one edit can count under several kinds. Kinds with no accepts are omitted. Accepts made before counts existed are not counted, so a name credited only by those has no entry, and the field is omitted when no listed name has a count. The owner and deleted accounts are never listed, and deleting an account removes its credits. On the detail **`contributor_count`** is always present (`0` when nobody has been credited yet) and **`contributors`** is omitted when empty; both are omitted only if the credits could not be read. Credits are recorded on accept, and accepts made before this field existed are backfilled the first time the detail is read (names only, not counts). **`contributor_display_names`** maps listed names to the display names they chose (omitted when none has one). Field meanings otherwise match the [list catalog](#deck-catalog) table. **`qa_verified`** is `true` when the **author** human-verified every text/audio aspect of the source deck's **current** facts; importers' sign-offs never count. The author's deck is the source of truth, so deleting a fact never turns the badge off and an unverified add turns it off before the next publish (cached up to 10 minutes; the author's writes refresh it immediately). **`description`** comes from the latest published snapshot; if the snapshot has none, the server falls back to the source deck’s stored description.

**Inclusion rules:** Same as the list — public, published source deck only. Private, unpublished, or import rows → **404**.

**Errors:**

| Status | Typical cause |
| ------ | ------------- |
| **404** | `Deck not found in catalog` — ID missing, not public, not published, or is an import row. |
| **500** | Server error loading catalog deck (`Error loading catalog deck`). |

---

### Publish a deck

**Endpoint:** `POST /api/decks/{id}/publish`

**Who:** Owner of a **source** deck (not an import row).

**Request body:**

```json
{
  "visibility": "public"
}
```

| Case | `visibility` in body |
| ---- | -------------------- |
| **First publish** (`published_version == 0`) | **Required** — must be `"public"`. |
| **Republish** (`published_version > 0`) | Omit, or send exactly the stored value. A different value → **400** `cannot change visibility after publishing`. |

**Success (200):**

```json
{
  "data": {
    "published_version": 2,
    "visibility": "public"
  },
  "meta": {
    "msg": "published"
  }
}
```

**Server behavior:** Increments `published_version`, writes `deck:{id}:snapshot:v{N}`, copy-on-write versioned facts/media, updates deck `visibility` on first publish.

**Errors:**

| Status | Typical `msg` |
| ------ | ------------- |
| **400** | `first publish requires visibility public`, `invalid visibility`, `cannot change visibility after publishing`, `cannot publish an imported deck` |
| **403** | `Not authorized` |
| **404** | `Deck not found` |
| **409** | `no changes to publish` (working copy identical to previous snapshot) |

---

### Publish preview (unpublished changes)

**Endpoint:** `GET /api/decks/{id}/publish-preview`

**Who:** Owner of a **source** deck (not an import row).

**Purpose:** Diff the author’s **working copy** against the last published snapshot. Used by clients to flash “unpublished changes” and show a summary before `POST /publish`. See [publish-preview-and-update-indicators.md](publish-preview-and-update-indicators.md).

**Query:** optional `detail=1` (or `true`) — include fact id/preview rows and `media_changes`.

**Success (200) — counts (default):**

```json
{
  "data": {
    "published_version": 3,
    "has_unpublished_changes": true,
    "facts": { "added": 1, "edited": 3, "removed": 0 },
    "media": { "added": 2, "updated": 1, "deleted": 1 },
    "tags": {
      "deck": { "added": 1, "removed": 0 },
      "facts": { "added": 4, "removed": 2, "facts_changed": 3 }
    },
    "card_templates_changed": 1,
    "meta_changed": false
  },
  "meta": { "msg": "ok" }
}
```

For a deck that has been published before, `has_unpublished_changes` matches whether `POST /publish` would succeed:
`false` means a republish would return **409** (no changes). A never-published deck (`published_version == 0`) gets a
clean preview (`has_unpublished_changes: false`, zero counts) because there is no snapshot to diff, but its first
`POST /publish` still succeeds.

`meta_changed` is true when the deck **name**, **description**, **fields**, **field_tags**, and/or **rate** differ from the last manifest. All deck metadata is in the publish fingerprint, so a metadata-only edit also sets `has_unpublished_changes: true` and `POST /publish` succeeds.

**Errors:**

| Status | Typical `msg` |
| ------ | ------------- |
| **400** | `publish preview is only available for source decks` |
| **403** | `Not authorized` |
| **404** | `Deck not found` |

---

### Import a published deck

**Endpoint:** `POST /api/decks/import`

**Who:** Any authenticated user (need not own the source). Use [Deck catalog](#deck-catalog) to find a `source_deck_id`, or pass an ID you already know.

**Request body:**

```json
{
  "source_deck_id": "a1b2c3d4e5f6"
}
```

`source_deck_id` is required (empty → **400** `source_deck_id is required`).

**Success (201):**

```json
{
  "data": {
    "id": "z9y8x7w6v5u4",
    "source_deck_id": "a1b2c3d4e5f6",
    "source_version": 3,
    "imported_at": "2026-05-22T12:00:00.000000000Z"
  },
  "meta": {
    "msg": "imported"
  }
}
```

Use **`data.id`** as the import deck ID for study and for `GET/POST …/updates` and `…/sync`.

**Requirements on source:**

- Deck exists.
- `published_version > 0`.
- `visibility` is **`public`** (effective visibility).
- Source is not itself an import (`cannot import an imported deck`).
- Importer is not the source owner (`cannot import your own deck`).
- Importer does not already own an import of this source (`deck already imported`).

**Errors:**

| Status | Typical `msg` |
| ------ | ------------- |
| **404** | `source deck not found` |
| **403** | `source deck is not importable`, `source deck has not been published`, `cannot import an imported deck`, `cannot import your own deck` |
| **409** | `deck already imported` |
| **400** | Other validation failures |

---

### Import update workflow (preview + apply)

After import, keep the deck aligned with the author's publishes using two endpoints on the same **`{importId}`**:

1. **`GET /api/decks/{importId}/updates`** — preview what changed (read-only diff from pinned `source_version` to the source's latest `published_version`).
2. **`POST /api/decks/{importId}/sync`** — apply those changes (mutates the import deck to the target snapshot).

**Typical flow:**

| Step | Action |
| ---- | ------ |
| 1 | `GET …/updates` — show `added_facts`, `removed_facts`, `edited_facts`, `media_changes`, `card_template_changes` (plus overlay `aligned` / `default_action`). |
| 2 | If `source_version == latest_version`, stop (already up to date; diff arrays are empty). |
| 3 | If the importer accepts, `POST …/sync` with an **empty body**, `{ "target_version": 0 }`, and/or per-fact `decisions[]` (`accept` \| `keep`). |

**You do not need to copy `latest_version` from the GET response into sync.** When `target_version` is omitted or `0`, the server advances the import deck to the source's current `published_version` (same value as `latest_version` in the updates response).

Pass **`target_version` explicitly** only when syncing to a **specific intermediate publish**, not the newest one — e.g. pinned at 3, author published 5, but you want version 4 only. Then send `{ "target_version": 4 }`. The value must satisfy `source_version < target_version <= source.published_version`. Note: `GET …/updates` always diffs pinned → **latest**; it does not preview a partial sync to an intermediate version.

---

### Get import updates (diff)

**Endpoint:** `GET /api/decks/{importId}/updates`

**Who:** Owner of an **import** deck.

**Request:** No body.

**Summary (`?summary=true`):** a lighter response without fact bodies: `source_version`, `latest_version`, `added_fact_ids`, `removed_fact_ids`, `edited_fact_ids`, `media_change_count`, `card_template_change_count`, `change_summary`, description changes, and `added_card_count` / `removed_card_count` / `edited_card_count` (the cards those facts have in the latest snapshot, or the pinned one for removals: one per stored card template, or one for a fact without templates).

**Success (200):** Diff from the import’s pinned `source_version` to the source’s latest `published_version`. Includes full fact bodies for added/removed rows, overlay metadata (`has_local_overlay`, `local`, `aligned` / `default_action`), and `card_template_changes`.

```json
{
  "data": {
    "source_version": 3,
    "latest_version": 4,
    "added_facts": [
      {
        "fact_id": "local001",
        "fact": {
          "id": "local001",
          "entries": [
            { "text": "Orange" },
            { "text": "オレンジ" }
          ]
        },
        "has_local_overlay": true,
        "local": true,
        "aligned": true
      }
    ],
    "removed_facts": [
      {
        "fact_id": "fact0002",
        "fact": {
          "id": "fact0002",
          "entries": [
            { "text": "Banana" },
            { "text": "バナナ" }
          ]
        },
        "has_local_overlay": true,
        "local": true,
        "default_action": "keep"
      }
    ],
    "edited_facts": [
      {
        "fact_id": "fact0001",
        "before": {
          "id": "fact0001",
          "entries": [
            { "text": "Apple", "audio": "sourceaud1" },
            { "text": "リンゴ" }
          ]
        },
        "after": {
          "id": "fact0001",
          "entries": [
            { "text": "Apple", "audio": "authaud001" },
            { "text": "りんご" }
          ]
        },
        "has_local_overlay": true,
        "local": true,
        "aligned": true
      }
    ],
    "media_changes": [
      {
        "media_id": "pron123456",
        "before_hash": "sha256:abc…",
        "after_hash": "sha256:def…",
        "before_bytes": 12345,
        "after_bytes": 23456
      }
    ],
    "card_template_changes": [
      {
        "fact_id": "fact0001",
        "added_templates": [[[1], [0]]],
        "removed_templates": []
      }
    ],
    "change_summary": ""
  },
  "meta": {
    "msg": "ok"
  }
}
```

When already up to date: `source_version == latest_version` and diff arrays are empty.

| Field | Meaning |
| ----- | ------- |
| `aligned` | Overlay (or local fact) already matches the published target — default sync action is **accept** (clear overlay / graduate out of `local_facts`). |
| `default_action` | On removals with a local overlay: usually `"keep"` so the importer retains the private copy unless they choose `accept`. |
| `card_template_changes` | Templates added/removed on the source between pinned and latest; sync never deletes importer cards for removed templates. |

`edited_facts` lists only facts whose **versioned content** differs between snapshots (not every fact in the deck).

**Errors:**

| Status | Typical `msg` |
| ------ | ------------- |
| **400** | `updates are only available for imported decks`, or source missing |
| **403** | `Not authorized` |
| **404** | `Deck not found` |

---

### Sync an imported deck

**Endpoint:** `POST /api/decks/{importId}/sync`

**Who:** Owner of the import deck.

**Request body (optional):**

```json
{
  "target_version": 4,
  "decisions": [
    { "fact_id": "fact0001", "action": "accept" },
    { "fact_id": "fact0002", "action": "keep" }
  ]
}
```

| Field | Behavior |
| ----- | -------- |
| Omitted or `target_version: 0` | Advance to the source’s current `published_version`. **Default for the preview → sync workflow** — no need to pass `latest_version` from `GET …/updates`. |
| `target_version` | Must satisfy `source_version < target_version <= source.published_version`. Use only to land on a specific intermediate publish, not the newest. |
| `decisions[]` | Optional per-fact `action`: `"accept"` or `"keep"`. Omitted facts use defaults from the updates diff (`aligned` → accept; removed-with-overlay → keep). |

**Success (200):**

```json
{
  "data": {
    "source_version": 4
  },
  "meta": {
    "msg": "synced"
  }
}
```

**Server behavior:** Bumps pinned version; rebuilds import fact set from target manifest; preserves private overlays / `local_facts` / `hidden_facts` according to decisions; removes importer cards only for facts the importer **accepts** as removed; adds cards for newly accepted facts. Also copies **`name`** and **`fields`** from the target snapshot manifest into the import deck row. **`rate`** is importer-owned study pacing and is **not** overwritten by sync (a prior importer `rate` set via PATCH is preserved). Template removals never delete importer-owned cards.

**Errors:**

| Status | Typical `msg` |
| ------ | ------------- |
| **400** | `not an imported deck`, `invalid target version`, … |
| **403** | `Not authorized` |
| **404** | `Deck not found` |

---

### Sharing: extended deck & fact behavior

#### PATCH deck on import decks

| Field | Import deck |
| ----- | ----------- |
| **`rate`** | **Required.** Only mutable deck field. Must be 1–1000. Changing rate restaggers **unseen** cards the same way as on source decks (see [Update a Deck](#update-a-deck)). |
| **`name`** | Locked to snapshot / sync. Must be **omitted** (non-empty value → **400** `cannot change name on an imported deck`). |
| **`fields`** | Locked. Must be **omitted** (non-empty array → **400** `cannot change fields on an imported deck`). |
| **`visibility`** | Not applicable. Non-empty value → **400** `cannot change visibility on an imported deck`. |

Omitting **`rate`** on an import deck PATCH → **400** `Rate is required for imported deck updates`.

#### Facts on import decks

| Method | Path | Import deck |
| ------ | ---- | ------------- |
| GET | `/api/decks/{id}/facts`, `…/facts/{factId}`, next-card | Pinned snapshot `entries`, with private overlay when present. |
| POST / PATCH / DELETE | facts routes | Private overlay / `local_facts` / hide (does not notify the author). |

Full request/response examples: [Private overlay fact mutations](#private-overlay-fact-mutations).

#### Contributions (import → author)

Resource-specific contribution routes replace the removed `/feedback` API. Saving an overlay **never** creates a contribution — the importer must call an explicit submit route. Full API + examples: [Import overlays & contributions](#import-overlays--contributions). Design doc: [import-local-overlays-contributions.md](import-local-overlays-contributions.md).

#### Cards on import decks

Same as a normal owned deck: `GET/POST/PATCH/DELETE` card routes work; scheduling and templates are importer-specific.

#### Media for importers

- Importers download published author media via `GET /api/media/{id}?v=<version>`.
- Bytes are served from the **versioned** blob, not the author’s working copy.
- `v` is required for non-owners and must be a positive integer.
- Importers may upload **their own** media with `POST /api/media` and `deck_id={importId}` for private overlays / contributions.
- Importers cannot upload or delete another user’s working-copy media.

#### Tags on import decks

Tag associations are keyed by the **importer** (independent from the author). See tag routes in [§4 Tags](#4-tags).

---

### Import overlays & contributions

Private **overlays** let an importer edit facts on an import deck without changing the author’s snapshot. **Contributions** are a separate, explicit “send to author” step on resource-specific routes. Submit on the **import** deck id; list / accept / status / media preview on the **source** deck id.

Examples below use source `srcdeck12345`, import `impdeck12345`, and snapshot fact `fact0001`. All routes require `Authorization: Bearer <token>` for the importer or author as noted.

**Rules:**

- Overlay writes (POST/PATCH/DELETE facts) never create or update a contribution.
- Submission bodies never include `type` — the server derives internal `type` from the route.
- Accepted contributions update the author’s **working copy** only; the author must still [publish](#publish-a-deck) before importers see them via updates/sync.

| Internal `type` | Submit route (import id) |
| --------------- | ------------------------ |
| `fact_edit` | `POST …/contributions/facts/{factId}/edit` |
| `fact_add` | `POST …/contributions/facts/{factId}/add` |
| `fact_tag_update` | `POST …/contributions/facts/{factId}/tags` |
| `deck_tag_update` | `POST …/contributions/deck-tags` |
| `template_add` | `POST …/contributions/facts/{factId}/templates` |
| `field_rename` | `POST …/contributions/fields/rename` |
| `description_edit` | `POST …/contributions/description` |
| `report` | `POST …/contributions/facts/{factId}/report` (inbox only; cannot accept) |
| `qa_review` | `POST …/contributions/qa-review` (author adopts the importer's QA sign-offs) |

#### Private overlay fact mutations

Same fact endpoints as [§3 Facts](#3-facts); on import decks they write private state only.

##### Add private facts

**Endpoint:** `POST /api/decks/{importId}/facts/{operation}`

**Who:** Import deck owner.

**Request:**

```json
{
  "facts": [
    {
      "entries": [
        { "text": "Orange" },
        { "text": "オレンジ" }
      ],
      "tags": ["food"]
    }
  ],
  "template": [
    [[0], [1]],
    [[1], [0]]
  ]
}
```

**Success (200):**

```json
{
  "data": {
    "fact_length": 1,
    "fact_ids": ["k3x9q2ab"]
  },
  "meta": {
    "msg": "operation appended facts successfully, added 1 facts"
  }
}
```

Facts are stored under the import’s private overlay + `local_facts`; `fact_ids` are the new local facts' IDs.

##### Update a private overlay

**Endpoint:** `PATCH /api/decks/{importId}/facts/{factId}`

**Request:**

```json
{
  "entries": [
    { "text": "Apple", "audio": "impaud0001" },
    { "text": "りんご" }
  ]
}
```

**Success (200):**

```json
{
  "data": {
    "fact_id": "fact0001"
  },
  "meta": {
    "msg": "Fact updated successfully"
  }
}
```

##### Delete or hide a private fact

**Endpoint:** `DELETE /api/decks/{importId}/facts/{factId}`

**Success (200):**

```json
{
  "data": {
    "fact_id": "fact0001"
  },
  "meta": {
    "msg": "Fact deleted successfully"
  }
}
```

Snapshot facts soft-hide privately; local-only facts are removed from the import. Does not notify the author or alter submitted contributions.

##### List / get resolved facts

**Endpoint:** `GET /api/decks/{importId}/facts?limit=50&offset=0`

**Success (200):** Overlay → snapshot resolution; includes `local_facts`; omits `hidden_facts`. Facts the
importer added (`local_facts`) carry `"local": true` (omitted otherwise), here and on
`GET /api/decks/{importId}/facts/{factId}`: send their edits to the author as `fact_add`, not `fact_edit`.

```json
{
  "data": {
    "facts": [
      {
        "id": "fact0001",
        "entries": [
          { "text": "Apple", "audio": "impaud0001" },
          { "text": "りんご" }
        ],
        "tags": []
      },
      {
        "id": "local001",
        "entries": [
          { "text": "Orange" },
          { "text": "オレンジ" }
        ],
        "tags": [
          { "id": "tag00001", "name": "food", "description": "" }
        ],
        "local": true
      }
    ]
  },
  "meta": {
    "msg": "Facts retrieved successfully",
    "count": 2,
    "has_more": false,
    "limit": 50,
    "offset": 0,
    "total": 2
  }
}
```

**Endpoint:** `GET /api/decks/{importId}/facts/{factId}`

```json
{
  "data": {
    "fact": {
      "id": "fact0001",
      "entries": [
        { "text": "Apple", "audio": "impaud0001" },
        { "text": "りんご" }
      ],
      "tags": []
    }
  },
  "meta": {
    "msg": "Fact retrieved successfully"
  }
}
```

Updates/sync with overlay metadata: [Get import updates (diff)](#get-import-updates-diff) and [Sync an imported deck](#sync-an-imported-deck).

#### Submit contributions (importer)

All submit routes use the **import** deck id and return **201** with the same envelope shape (`contribution_id`, `source_deck_id`, `type`, `status`, optional `fact_id`).

##### Fact edit (current overlay)

**Endpoint:** `POST /api/decks/{importId}/contributions/facts/{factId}/edit`

Requires an existing private overlay that differs from the pinned snapshot. Optional body fields: `entry_index`, `message`. The server freezes current overlay entries as `proposed_entries` (clients do not resend entries).

**Request:**

```json
{
  "entry_index": 0,
  "message": "Replaced the incorrect pronunciation"
}
```

**Success (201):**

```json
{
  "data": {
    "contribution_id": "cont0001",
    "source_deck_id": "srcdeck12345",
    "fact_id": "fact0001",
    "type": "fact_edit",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

Upload private audio/images first via `POST /api/media` with `deck_id={importId}`, then save media ids into the overlay before submitting.

##### Fact add (local fact)

**Endpoint:** `POST /api/decks/{importId}/contributions/facts/{factId}/add`

`{factId}` must be in `local_facts`. Optional `message`.

The contribution's `add_tags` holds the names of the importer's tags on the fact at submit time; accepting it
creates the fact on the source deck with those tags (created by name for the author if missing). The author has
no fact to receive a `fact_tag_update` for, so after changing a local fact's tags, submit `fact_add` again: it
refreshes the open contribution's entries and tags.

**Request:**

```json
{
  "message": "This common word is missing"
}
```

**Success (201):**

```json
{
  "data": {
    "contribution_id": "cont0006",
    "source_deck_id": "srcdeck12345",
    "fact_id": "newfact001",
    "type": "fact_add",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

On accept, the author receives the **same** `fact_id` (no remapping).

##### Deck tags

**Endpoint:** `POST /api/decks/{importId}/contributions/deck-tags`

**Request:**

```json
{
  "add_tags": ["beginner", "travel"],
  "remove_tags": ["advanced"],
  "message": "These names better describe the deck"
}
```

**Success (201):**

```json
{
  "data": {
    "contribution_id": "cont0002",
    "source_deck_id": "srcdeck12345",
    "type": "deck_tag_update",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

##### Fact tags

**Endpoint:** `POST /api/decks/{importId}/contributions/facts/{factId}/tags`

`{factId}` must be in the pinned snapshot. A fact in `local_facts` returns **400**
`fact is in local_facts: its tags go with fact_add`: re-submit its `fact_add` instead.

**Request:**

```json
{
  "add_tags": ["noun", "food"],
  "remove_tags": ["verb"],
  "message": "Apple is a noun, not a verb"
}
```

**Success (201):**

```json
{
  "data": {
    "contribution_id": "cont0003",
    "source_deck_id": "srcdeck12345",
    "fact_id": "fact0001",
    "type": "fact_tag_update",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

##### Card template addition

**Endpoint:** `POST /api/decks/{importId}/contributions/facts/{factId}/templates`

**Request:**

```json
{
  "template": [[1], [0]],
  "message": "A reverse card would be useful"
}
```

**Success (201):**

```json
{
  "data": {
    "contribution_id": "cont0004",
    "source_deck_id": "srcdeck12345",
    "fact_id": "fact0001",
    "type": "template_add",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

##### Field rename

**Endpoint:** `POST /api/decks/{importId}/contributions/fields/rename`

`proposed_fields` must be the same length as pinned deck `fields`. `proposed_field_tags` (optional) suggests column tags, one per column (`""` = untagged; same format as `field_tags`); leave it out to suggest no tag change. Names or tags must differ from the pinned ones; for a tag-only suggestion send the current names. A later suggestion from the same importer adds to the open one, column by column. Accepting applies names only if they were changed, and tags only for the columns whose tag was changed.

**Request:**

```json
{
  "proposed_fields": ["Word", "Translation"],
  "message": "Use clearer field labels"
}
```

**Success (201):**

```json
{
  "data": {
    "contribution_id": "cont0005",
    "source_deck_id": "srcdeck12345",
    "type": "field_rename",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

##### Deck description

**Endpoint:** `POST /api/decks/{importId}/contributions/description`

`proposed_description` is trimmed, required, at most 500 characters, and must differ from the pinned
snapshot description. On accept the source working-copy description is replaced; publish and sync propagate it.

**Request:**

```json
{
  "proposed_description": "Everyday Japanese verbs with audio",
  "message": "Mention the audio"
}
```

**Success (201):** same shape as field rename, with `"type": "description_edit"`.

##### Message-only report

**Endpoint:** `POST /api/decks/{importId}/contributions/facts/{factId}/report`

**Request:**

```json
{
  "message": "The explanation is misleading, but I do not have a replacement yet"
}
```

**Success (201):**

```json
{
  "data": {
    "contribution_id": "cont0007",
    "source_deck_id": "srcdeck12345",
    "fact_id": "fact0001",
    "type": "report",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

Reports appear in the author inbox but **cannot be accepted** (`report cannot be accepted` → resolve/dismiss via PATCH).

**Typical submit errors:**

| Status | Typical `msg` |
| ------ | ------------- |
| **400** | `overlay required: fact has no private overlay`, `overlay must differ from snapshot`, `fact_id must be in local_facts`, `add_tags or remove_tags is required`, `proposed_fields length must match pinned fields`, `message is required`, … |
| **403** | `Not authorized`, `contributions are only available on imported decks` |
| **404** | `deck not found`, `fact not found`, `source deck not found` |

##### QA review request

**Endpoint:** `POST /api/decks/{importId}/contributions/qa-review`

**Who:** Import deck owner. **Request body:** optional `{ "message": "…" }`.

Asks the author to adopt the caller's QA sign-offs so they count toward the catalog badge. The server collects every
human sign-off by the caller on the import's QA facts (local facts excluded) that carries a content `fingerprint`
matching the author's **current** content, and freezes that list on the contribution. One open request per
importer and deck: calling again refreshes it (new list, `updated_at` bumped). The server also does this itself
after every human sign-off the importer saves (`PUT …/facts/{factId}/quality` on the import), so the author's inbox
stays current without this call; clients may still call it, e.g. to show the summary. Fields the author dismissed in an earlier request from
the same importer are left out (re-verifying changed content offers them again), so a call can return
`nothing to review` after a dismissal. Design:
[`qa-review-requests.md`](qa-review-requests.md).

**Success (201):**

```json
{
  "data": {
    "contribution_id": "cont0009",
    "source_deck_id": "srcdeck12345",
    "type": "qa_review",
    "status": "open",
    "qa_review": { "facts": 120, "aspects": 240 }
  },
  "meta": { "msg": "contribution submitted" }
}
```

| Status | `msg` |
| ------ | ----- |
| **400** | `nothing to review` (no transferable sign-offs), `cannot request review of your own deck`, `contributions are only available on imported decks`, `message must be between 1 and 2000 characters` |

**Preview (author):** `GET /api/decks/{sourceId}/contributions/{contributionId}/qa-review` evaluates each frozen
sign-off now: `ready` (content matches, not yet signed by the author), `changed` (the author's content differs or
the entry is gone), `verified` (already signed by the author), `removed` (fact no longer on the deck). Works for any
status. **400** for other contribution types.

```json
{
  "data": {
    "summary": { "ready": 230, "changed": 6, "verified": 4, "removed": 0 },
    "facts": [
      {
        "fact_id": "fact0001",
        "preview": "Apple",
        "aspects": [
          { "entry": 0, "aspect": "text", "status": "ready" },
          { "entry": 0, "aspect": "audio", "status": "changed" }
        ]
      }
    ]
  },
  "meta": { "msg": "ok" }
}
```

**Accept:** [Accept a contribution](#accept-a-contribution) signs every `ready` sign-off in the author's name and
skips the rest; the response's `qa_review` adds `signed_aspects`, `signed_facts` (distinct facts with at least
one signed field, added to the reporter's `qa_facts` count) and `skipped_aspects`. Accepting an already
accepted `qa_review` → **400** `cannot modify accepted contribution`. Inbox rows carry the `qa_review` summary and
no `fact_id`.

#### My contributions (contributor)

Lets contributors see what happened to their work, so the app can thank them.

##### Get my contributions

**Endpoint:** `GET /api/contributions/mine`

**Who:** Any signed-in user (their own contributions).

**Success (200):**

```json
{
  "data": {
    "counts": { "total": 3, "new_clips": 2, "reports": 1 },
    "outcomes": [
      {
        "contribution_id": "cont0001",
        "source_deck_id": "srcdeck12345",
        "deck_name": "JLPT N5 Core",
        "type": "report",
        "status": "resolved",
        "fact_preview": "りんご",
        "by": "alice",
        "at": "2026-11-29T20:00:00.123Z",
        "seen": false
      }
    ],
    "unseen": 1,
    "unseen_by_deck": { "srcdeck12345": 1 }
  },
  "meta": { "msg": "ok" }
}
```

**`counts`** sums the user's [`contributor_counts`](#get-one-catalog-deck) kinds over every deck they are credited on. **`outcomes`** lists, newest first, the last 50 times an author closed one of the user's contributions: `status` is `accepted`, `resolved` or `dismissed`, and each contribution is reported at most once per status (closing it the same way again records nothing, so a mistaken dismissal followed by a fix reports both). `at` has millisecond precision. **`fact_preview`** quotes the first entry text of the proposal or the reported fact (up to 80 characters; omitted when there is none). **`seen`** / **`unseen`** follow the mark set below. Outcomes and the mark are deleted with the account, and a deleted account gets no new credit, counts or outcomes.

##### Mark contributions seen

**Endpoint:** `POST /api/contributions/mine/seen`

**Request body:** `{ "seen_until": "2026-11-29T20:00:00.123Z", "source_deck_id": "srcdeck12345" }` — `seen_until` is the `at` of the newest outcome the client showed, so outcomes that arrive meanwhile stay unseen. With `source_deck_id` (a deck's own contributions box) only that deck's outcomes are marked; without it, every deck's are. An earlier time than the current mark is ignored, a later one is capped at the current time, and a `source_deck_id` none of the user's outcomes belong to is ignored. An outcome is seen when either mark covers it, and **`unseen_by_deck`** counts the unseen ones per source deck (decks with none omitted).

**Success (200):** `{ "meta": { "msg": "ok" } }`. **400** `seen_until required` when the time is missing or the body is invalid.

#### Author contribution inbox

All author routes use the **source** deck id (`srcdeck12345`).

##### List contributions

**Endpoint:** `GET /api/decks/{sourceId}/contributions`

**Who:** Source deck owner.

**Query parameters** (all optional; combine with AND):

| Parameter | Description |
| --------- | ----------- |
| `status` | `open`, `resolved`, `dismissed`, `accepted` |
| `type` | `fact_edit`, `fact_add`, `fact_tag_update`, `deck_tag_update`, `template_add`, `field_rename`, `description_edit`, `report` |
| `reporter` | Exact username |
| `fact_id` | Exact fact id |
| `media_type` | Derived filter (e.g. `audio`) |
| `limit` / `offset` | Pagination (same defaults/max as other list routes) |

**Example:** `GET /api/decks/srcdeck12345/contributions?status=open&type=fact_edit&media_type=audio&reporter=bob&fact_id=fact0001&limit=50&offset=0`

**Success (200):**

```json
{
  "data": {
    "contributions": [
      {
        "id": "cont0001",
        "source_deck_id": "srcdeck12345",
        "import_deck_id": "impdeck12345",
        "fact_id": "fact0001",
        "reporter": "bob",
        "reporter_display_name": "Bobby",
        "source_version": 3,
        "type": "fact_edit",
        "message": "Replaced the incorrect pronunciation",
        "entry_index": 0,
        "reported_fact": {
          "id": "fact0001",
          "entries": [
            { "text": "Apple", "audio": "sourceaud1" },
            { "text": "リンゴ" }
          ]
        },
        "proposed_entries": [
          { "text": "Apple", "audio": "impaud0001" },
          { "text": "りんご" }
        ],
        "media_changes": [
          { "type": "audio", "action": "edit", "entry_index": 0 }
        ],
        "media_attachments": [
          {
            "attachment_id": "attach01",
            "source_media_id": "impaud0001",
            "references": [{ "entry_index": 0, "field": "audio" }],
            "filename": "apple.mp3",
            "mime": "audio/mpeg",
            "size": 51200,
            "checksum": "sha256:abc123",
            "preview_path": "/api/decks/srcdeck12345/contributions/cont0001/media/attach01"
          }
        ],
        "status": "open",
        "created_at": "2026-07-17T20:00:00Z",
        "updated_at": "2026-07-17T20:00:00Z",
        "edit": {
          "deck_id": "srcdeck12345",
          "fact_id": "fact0001",
          "get_fact_path": "/api/decks/srcdeck12345/facts/fact0001",
          "patch_fact_path": "/api/decks/srcdeck12345/facts/fact0001"
        }
      }
    ]
  },
  "meta": {
    "msg": "ok",
    "count": 1,
    "total": 1,
    "limit": 50,
    "offset": 0,
    "has_more": false
  }
}
```

`reporter_display_name` is the display name the reporter chose (omitted when unset); the PATCH and accept responses
carry it too. List item fields vary by `type` (e.g. tag contributions include `add_tags` / `remove_tags` / `reported_tags`; field rename includes `proposed_fields` / `reported_fields`, plus `proposed_field_tags` / `reported_field_tags` when tags were suggested).

##### Preview contribution media

**Endpoint:** `GET /api/decks/{sourceId}/contributions/{contributionId}/media/{attachmentId}`

**Who:** Source deck owner.

`attachmentId` is a frozen attachment ID or a media ID in the proposed entries; any other ID returns `404`.

Returns **binary** media (not JSON):

```http
HTTP/1.1 200 OK
Content-Type: audio/mpeg
Content-Length: 51200
ETag: "sha256:abc123"

<audio bytes>
```

##### Accept a contribution

**Endpoint:** `POST /api/decks/{sourceId}/contributions/{contributionId}/accept`

**Who:** Source deck owner. **Request body:** none.

Applies the stored proposal to the author’s working copy and sets `status` to `accepted`. Author must still publish for importers to see the change.

**Success (200) — fact_edit example:**

```json
{
  "data": {
    "id": "cont0001",
    "source_deck_id": "srcdeck12345",
    "fact_id": "fact0001",
    "reporter": "bob",
    "import_deck_id": "impdeck12345",
    "source_version": 3,
    "type": "fact_edit",
    "message": "Replaced the incorrect pronunciation",
    "entry_index": 0,
    "status": "accepted",
    "reported_fact": {
      "id": "fact0001",
      "entries": [
        { "text": "Apple", "audio": "sourceaud1" },
        { "text": "リンゴ" }
      ]
    },
    "proposed_entries": [
      { "text": "Apple", "audio": "impaud0001" },
      { "text": "りんご" }
    ],
    "media_attachments": [
      {
        "attachment_id": "attach01",
        "source_media_id": "impaud0001",
        "references": [{ "entry_index": 0, "field": "audio" }],
        "filename": "apple.mp3",
        "mime": "audio/mpeg",
        "size": 51200,
        "checksum": "sha256:abc123",
        "available": false
      }
    ],
    "accepted_media_mapping": {
      "impaud0001": {
        "author_media_id": "authaud001",
        "checksum": "sha256:abc123"
      }
    },
    "working_copy_updated": true,
    "created_at": "2026-07-17T20:00:00Z",
    "updated_at": "2026-07-17T20:05:00Z",
    "accepted_at": "2026-07-17T20:05:00Z"
  },
  "meta": {
    "msg": "contribution accepted"
  }
}
```

**Success (200) — deck_tag_update example:**

```json
{
  "data": {
    "id": "cont0002",
    "source_deck_id": "srcdeck12345",
    "import_deck_id": "impdeck12345",
    "reporter": "bob",
    "source_version": 3,
    "type": "deck_tag_update",
    "message": "These names better describe the deck",
    "reported_tags": ["advanced", "vocabulary"],
    "add_tags": ["beginner", "travel"],
    "remove_tags": ["advanced"],
    "status": "accepted",
    "working_copy_updated": true,
    "created_at": "2026-07-17T20:00:00Z",
    "updated_at": "2026-07-17T20:05:00Z",
    "accepted_at": "2026-07-17T20:05:00Z"
  },
  "meta": {
    "msg": "contribution accepted"
  }
}
```

##### Resolve or dismiss (without accepting)

**Endpoint:** `PATCH /api/decks/{sourceId}/contributions/{contributionId}`

**Request:**

```json
{
  "status": "dismissed"
}
```

Allowed statuses: `open`, `resolved`, `dismissed`. Terminal cleanup on media-bearing rows prevents returning to `open` (`cannot reopen media-bearing contribution after cleanup`).

**Success (200):**

```json
{
  "data": {
    "id": "cont0001",
    "source_deck_id": "srcdeck12345",
    "import_deck_id": "impdeck12345",
    "fact_id": "fact0001",
    "reporter": "bob",
    "source_version": 3,
    "type": "fact_edit",
    "message": "Replaced the incorrect pronunciation",
    "entry_index": 0,
    "reported_fact": {
      "id": "fact0001",
      "entries": [
        { "text": "Apple", "audio": "sourceaud1" },
        { "text": "リンゴ" }
      ]
    },
    "proposed_entries": [
      { "text": "Apple", "audio": "impaud0001" },
      { "text": "りんご" }
    ],
    "media_attachments": [
      {
        "attachment_id": "attach01",
        "source_media_id": "impaud0001",
        "references": [{ "entry_index": 0, "field": "audio" }],
        "filename": "apple.mp3",
        "mime": "audio/mpeg",
        "size": 51200,
        "checksum": "sha256:abc123",
        "available": false
      }
    ],
    "status": "dismissed",
    "created_at": "2026-07-17T20:00:00Z",
    "updated_at": "2026-07-17T20:05:00Z",
    "resolved_at": "2026-07-17T20:05:00Z",
    "edit": {
      "deck_id": "srcdeck12345",
      "fact_id": "fact0001",
      "get_fact_path": "/api/decks/srcdeck12345/facts/fact0001",
      "patch_fact_path": "/api/decks/srcdeck12345/facts/fact0001"
    }
  },
  "meta": {
    "msg": "contribution updated"
  }
}
```

**Typical author inbox errors:**

| Status | Typical `msg` |
| ------ | ------------- |
| **400** | `invalid type filter`, `invalid status filter`, `invalid status`, `report cannot be accepted`, … |
| **403** | `Not authorized`, `contribution inbox is only available on source decks` |
| **404** | `Deck not found`, `contribution not found` |
| **409** | `cannot reopen media-bearing contribution after cleanup`, `fact already exists`, … |

---

## 3. Facts

Editorial **quality** and importer **contributions** are in [7. Quality](#7-quality).

### Add Facts

**Endpoint:** `POST /api/decks/{id}/facts/{operation}`

> **Imported decks:** fact mutations write a **private overlay**. Use [Sync an imported deck](#sync-an-imported-deck) for author publishes, or submit a contribution via [Import overlays & contributions](#import-overlays--contributions).

**Parameters:**

- `id`: `a1b2c3d4e5f6` (your deck ID)
- `operation`: `append`

**Request Body:** An object with a required **`facts`** array and optional **`template`**. Each fact item has required **`entries`** and optional **`tags`** or **`tag_ids`** (not both on the same item). Optional top-level **`verified: true`** records the owner's human sign-off (`model: human`, score 10) on every text/audio aspect of the new facts — the app sends it for facts typed in; bulk uploads omit it so QA still covers them. Ignored on imported decks. Each **entry** is an object with optional `text`, `audio`, `image`, `video`, `json` (at least one content field required across the fact). **`fields` are not sent per fact** — use **`GET /api/decks/{id}`** (or PATCH the deck) for the deck’s `fields` list; that list supplies labels when studying (e.g. next-card `field` on each entry). The server generates a unique fact ID for each fact and creates one or more **cards** per fact depending on `template` (see **Template: default and sibling cards** below).

#### Optional tags (per fact)

Each element of **`facts`** may include optional tags in **one** of two forms on that item (not both):

| Field | Type | Use when |
|-------|------|----------|
| **`tags`** | tag **names** (`string[]`) | Bulk import / scripts — missing names are auto-created |
| **`tag_ids`** | existing tag **IDs** (`string[]`) | TagPicker UI — tags must already exist (`POST /api/tags`) |

Omit both fields or use `[]` for facts that should have no tags. Sending **`tags` and `tag_ids` on the same fact item** → **400** `provide either tags or tag_ids, not both`.

##### `tags` (names)

| Behavior | Detail |
|----------|--------|
| **Scope** | Tags apply **per fact** in the batch (fact A can have tags while fact B has none). |
| **Validation** | Same name rules as [`POST /api/tags`](#create-a-tag) (letters, numbers, spaces, `-`, `'`; max 50 characters). Invalid names → **400**. |
| **Reuse** | If a name already exists for your user (after normalization), that tag is reused. |
| **Create** | Missing names are auto-created for your user, then linked to the new fact. Counts toward the **1000 tags per user** limit. Distinct fact tags across the deck (union of all facts) capped at **200** → **400** `maximum fact tags per deck reached`. |
| **Dedup** | Duplicate names on the **same** fact (e.g. `"Noun"` and `" noun "`) are collapsed to one association. |

##### `tag_ids` (existing IDs)

| Behavior | Detail |
|----------|--------|
| **Validation** | Each id must be non-empty; unknown id → **404** `tag not found`. |
| **Ownership** | Tag must belong to the current user. |
| **Create** | Never auto-creates tags. |
| **Dedup** | Duplicate ids on the **same** fact collapse to one association. |

##### Both forms

| Behavior | Detail |
|----------|--------|
| **Storage** | Tags are **not** embedded in the fact JSON in Redis; associations are stored separately and returned on GET. |
| **Add response** | `POST …/facts/{operation}` returns `fact_length` and `fact_ids` — **not** tag objects. Use [`GET /api/decks/{id}/facts`](#get-all-facts) or [Get one fact](#get-one-fact) to read tags after create. |
| **Update** | [`PATCH /api/decks/{id}/facts/{factId}`](#update-a-fact) does **not** accept `tags` or `tag_ids`; add or remove tags with the [fact tag `PUT`/`DELETE`](#associate-a-tag-with-a-fact) routes or tag at create time. |

```json
{
  "facts": [
    { "entries": [{ "text": "Apple" }, { "text": "りんご" }], "tags": ["food", "noun"] },
    { "entries": [{ "text": "Book" }, { "text": "本" }] },
    { "entries": [{ "text": "Water" }, { "text": "水" }], "tags": ["noun"] },
    { "entries": [{ "text": "School" }, { "text": "学校" }] }
  ]
}
```

Example with media and multiple example sentences (each with its own audio). Put this object inside `"facts": [ … ]` in the full request. Ensure the deck’s `fields` (via **`PATCH /api/decks/{id}`**) has **seven** names in the same order as these seven entries so labels match when you study.

```json
{
  "entries": [
    { "text": "School" },
    { "text": "学校" },
    { "audio": "pron123" },
    { "image": "img456" },
    { "video": "vid789" },
    { "text": "I go to school every day.", "audio": "ex1aud" },
    { "text": "School starts at nine.", "audio": "ex2aud" }
  ]
}
```

#### Template: default and sibling cards

A **template** defines how a card shows a fact’s entries: **front** (question) and **back** (answer), each as a list of entry indices.

- **One card** is described by a **2D** value: `[[front indices], [back indices]]`.  
  Example: `[[0], [1]]` → front = entry 0, back = entry 1.  
  Example: `[[0], [1, 2, 3]]` → front = entry 0, back = entries 1, 2, 3.

- **Default when `template` is omitted:**  
  Every fact gets **one card** with the default layout: front = entry `0`, back = all others `[1, 2, …]`. So you don’t need to send `template` for simple “first entry = question, rest = answer” cards.

- **Sibling cards** are multiple cards from the **same** fact (e.g. word→translation and translation→word). To create them in one request, send a **3D** `template`: an **array of 2D templates**. The server creates one card per 2D template **for every fact** in the request.  
  Example: three cards per fact (entry 0→rest, entry 1→rest, entry 2→rest) for 3-entry facts:

```json
{
  "template": [
    [[0], [1, 2]],
    [[1], [0, 2]],
    [[2], [0, 1]]
  ]
}
```

So: **2D** = one card (one front/back split); **3D** = multiple cards per fact (sibling cards). If you send a single 2D template (e.g. `[[1], [0]]` for reversed only), the API also accepts it: it is treated as an array of one template, so every fact gets one reversed card.

Example — every fact gets two sibling cards (normal and reversed):

```json
{
  "template": [
    [[0], [1]],
    [[1], [0]]
  ]
}
```

Each fact gets one card with front=0/back=1 and one with front=1/back=0. To add a reversed card only for some facts, add those extra cards later with `POST /api/decks/{id}/card`.

> **Understanding the request:**
>
> - **`entries`**: Array of entry objects. Each entry has optional `text`, `audio`, `image`, `video`, `json` (at least one entry in the fact must have content). Entry index `i` lines up with **`deck.fields[i]`** for display labels when studying (see **Get Next Urgent Card**). Putting text and audio in the same entry (e.g. `{ "text": "I go to school.", "audio": "ex1id" }`) keeps that audio clearly associated with that sentence.
> - **`tags`** (optional, per fact): Array of tag **name** strings. Omit for untagged facts. See [Optional tags (per fact)](#optional-tags-per-fact) above.
> - **`template`** (optional): When empty or omitted, each fact gets **one card** with default `[[0], [1, 2, ...]]`. When provided, it must be a **3D** array: a list of 2D templates. **Every** fact gets one card per 2D template in that list (sibling cards). Each 2D template must be valid for every fact (same number of entries); indices must be in range, disjoint, and cover all entries.

**Response:**

```json
{
  "data": {
    "fact_length": 20,
    "fact_ids": ["fact0001", "fact0002", "…"]
  },
  "meta": {
    "msg": "operation appended facts successfully, added 20 facts"
  }
}
```

`fact_ids` lists the new facts' IDs in request order (on an imported deck, the new `local_facts`), so a client can
edit, tag or delete them without listing the deck. The response does **not** echo tag assignments: call **GET** facts
(or GET one fact) if you need `tags` on each fact.

### Get all facts

**Endpoint:** `GET /api/decks/{id}/facts`

**Query parameters (optional):** `limit` (default **50**, max **200**), `offset` (default **0**), and `sort` (default **`id`**). Omitted keys use those defaults; **`meta` echoes `limit`, `offset`, and `sort`** together with `count`, `has_more`, and `total` (deck fact count).

| Name | Description |
|------|-------------|
| `limit` | Page size. Invalid or non-positive values → default **50**; above max → **200**. |
| `offset` | Facts to skip after sorting (see `sort`). Negative → **0**. |
| `sort` | **`id`** (ascending) or **`created_at`** (oldest first, newest last; ties and facts without `created_at` by `id`). Other values → **400**. |
| `preview` | **`true`** returns the deck's `limit` oldest facts (`created_at` order) for a quick preview. The server remembers their ids, so after the first call for a deck, or the first since facts were added or removed, the cost depends on `limit`, not on the deck size. Ignores `offset` and `sort`; facts carry no `tags` or `local`, `data` has no `media_versions`, and `meta` has only `msg`, `count` and `limit`. |

**Request example** (first page; omit query string to use default `limit` and `offset`):

```http
GET /api/decks/{id}/facts?limit=50&offset=0
Authorization: Bearer <token>
```

**Response example** (two facts on first page; same `meta` shape when `limit`/`offset` are omitted from the URL):

```json
{
  "data": {
    "facts": [
      {
        "id": "b00k1ab2",
        "entries": [{ "text": "Book" }, { "text": "本" }],
        "tags": []
      },
      {
        "id": "x9k2m4np",
        "entries": [{ "text": "Apple" }, { "text": "りんご" }],
        "created_at": 1763846400000000,
        "tags": [
          { "id": "a1b2c3d4", "name": "food", "description": "" },
          { "id": "f6e5d4c3", "name": "noun", "description": "Parts of speech" }
        ]
      }
    ]
  },
  "meta": {
    "msg": "Facts retrieved successfully",
    "count": 2,
    "has_more": false,
    "limit": 50,
    "offset": 0,
    "sort": "id",
    "total": 2
  }
}
```

**`created_at`** is unix **microseconds**, set when the fact is created (facts added in one request keep request order);
it is omitted on facts created before the field existed.

Each fact always includes **`tags`**: an array of `{ "id", "name", "description" }` objects (empty array when none). A fact can have **many** tags; the list is sorted by **tag name** in list/detail responses. Tags are not stored inside the fact record in Redis; the API resolves them from per-user association keys. **Column labels are not returned on each fact** — use the deck’s **`fields`** from **`GET /api/decks/{id}`** (same order as `entries` indices).

**Imported decks:** `data` also includes **`media_versions`**, mapping each media id on the page's facts to its pinned
snapshot version (download it as `/api/media/{mediaId}?v={version}`). Ids missing from the map (e.g. local-fact media)
are fetched without `v`. The key is omitted for owned decks, and for imports whose snapshot manifest is unavailable.

```json
{ "media_versions": { "eloc-x9k2m4np-0-16762-1787232390671": 15 } }
```

### Get one fact

**Endpoint:** `GET /api/decks/{id}/facts/{factId}`

**Response:**

```json
{
  "data": {
    "fact": {
      "id": "x9k2m4np",
      "entries": [{ "text": "Apple" }, { "text": "りんご" }],
      "tags": [
        { "id": "a1b2c3d4", "name": "food", "description": "" },
        { "id": "f6e5d4c3", "name": "noun", "description": "Parts of speech" }
      ]
    }
  },
  "meta": { "msg": "Fact retrieved successfully" }
}
```

### Update a fact

**Endpoint:** `PATCH /api/decks/{id}/facts/{factId}`

**Parameters:** `id` (deck ID), `factId` (fact ID from GET facts or add-facts).

**Request Body:** Optional **`entries`** only — array of entry objects with optional `text`, `audio`, `image`, `video`, `json`. When provided, it replaces the fact’s entries. To rename or reorder **column labels**, use **`PATCH /api/decks/{id}`** with a new `fields` array (not this endpoint).

> **Imported decks:** fact mutations write a **private overlay** (do not change the author snapshot). Use [Sync an imported deck](#sync-an-imported-deck) for author publishes, or submit a **contribution** — see [Import overlays & contributions](#import-overlays--contributions).

```json
{
  "entries": [{ "text": "Apple" }, { "text": "りんご" }]
}
```

**Response:**

```json
{
  "data": { "fact_id": "x9k2m4np" },
  "meta": { "msg": "Fact updated successfully" }
}
```

### Delete a fact

**Endpoint:** `DELETE /api/decks/{id}/facts/{factId}`

> **Imported decks:** fact mutations write a **private overlay** (see [Import overlays & contributions](#import-overlays--contributions)).

**Parameters:** `id` (deck ID), `factId` (fact ID).

Permanently deletes the fact and all cards derived from it.

**Response:**

```json
{
  "data": { "fact_id": "x9k2m4np" },
  "meta": { "msg": "Fact deleted successfully" }
}
```

---

## 4. Tags

Tags are **per user**: you create them with `POST /api/tags`, then attach them to **decks** and/or **facts** with `PUT` routes (no JSON body on those `PUT`s). You can also pass optional **`tags`** (name strings) in the same request when:

- **[Creating a deck](#create-a-deck)** (`POST /api/decks`) — see [Optional tags (on create)](#optional-tags-on-create).
- **[Adding facts](#add-facts)** (`POST /api/decks/{id}/facts/{operation}`) — optional `tags` on each fact item; see [Optional tags (per fact)](#optional-tags-per-fact).

The server creates missing tags and links them in that request. Same tag can label many decks and many facts. For key layout and naming rules, see **[Tagging system design doc](tagging-system.md)**.

**Limits:** up to **1000** distinct tags per user; up to **100** deck-level tags per deck; up to **200** distinct fact tags per deck (union across all facts in that deck). Tag **names** allow Unicode letters and numbers, spaces, hyphen (`-`), and apostrophe (`'`); leading/trailing space is trimmed and internal runs of spaces collapse to one. Uniqueness is enforced on a **normalized** form (trim → collapse spaces → lowercase). **`tag_id`** is 8 lowercase alphanumeric characters.

Errors use `{ "msg": "..." }` (e.g. **409** `tag name already exists`, **400** validation or limits).

### Create a tag

**Endpoint:** `POST /api/tags`

```json
{
  "name": "Food Recipes",
  "description": "Cooking vocabulary"
}
```

**Response (201):**

```json
{
  "data": {
    "tag": {
      "id": "Kt8QmNz2",
      "name": "Food Recipes",
      "description": "Cooking vocabulary"
    }
  },
  "meta": { "msg": "Tag created successfully" }
}
```

### List your tags

**Endpoint:** `GET /api/tags`

Returns every tag you own (up to 1000). Order follows **sorted tag id** (not alphabetical by name)—sort client-side by `name` if you need that.

Each list item includes **usage metadata** (additive; older clients can ignore these fields):

| Field | Type | Description |
|-------|------|-------------|
| `deck_count` | int | Number of decks this tag is associated with |
| `fact_count` | int | Number of facts (across all your decks) with this tag |
| `used_on` | string[] | `"deck"` if `deck_count > 0`; `"fact"` if `fact_count > 0`; `[]` if the tag has no associations yet |

`POST /api/tags`, `GET /api/tags/{tagId}`, and deck/fact association responses still return only `{ id, name, description }`.

**Response:**

```json
{
  "data": {
    "tags": [
      {
        "id": "Kt8QmNz2",
        "name": "GRE",
        "description": "",
        "deck_count": 2,
        "fact_count": 0,
        "used_on": ["deck"]
      },
      {
        "id": "p4q5r6s7",
        "name": "verb",
        "description": "Part of speech",
        "deck_count": 0,
        "fact_count": 48,
        "used_on": ["fact"]
      },
      {
        "id": "z9y8x7w6",
        "name": "Japanese",
        "description": "JLPT prep",
        "deck_count": 1,
        "fact_count": 12,
        "used_on": ["deck", "fact"]
      },
      {
        "id": "a1b2c3d4",
        "name": "new-tag",
        "description": "",
        "deck_count": 0,
        "fact_count": 0,
        "used_on": []
      }
    ]
  },
  "meta": { "msg": "Tags retrieved successfully" }
}
```

### List tags for deck or fact pickers

Use optional **`used_on`** / **`deck_id`** / **`unused`** on `GET /api/tags` to narrow lists for UI. Tags remain one shared library per user. Omit `used_on` to list every tag (tag management).

| Endpoint | Role | Unused? |
|----------|------|---------|
| `?used_on=deck` | Deck **picker** (user-wide) | Yes |
| `?used_on=deck&deck_id={id}` | Tags **on this deck** (inventory) | No |
| `?used_on=fact&deck_id={id}` | Fact **picker** (this deck) | Yes (default) |
| `?used_on=fact&deck_id={id}&unused=exclude` | Tags on facts in this deck only | No |
| `?used_on=fact&deck_id={id}&unused=only` | Globally unused only | Only unused |
| `?used_on=fact` | — | N/A (**400**) |

- **Deck-only** tags appear in `?used_on=deck` but not `?used_on=fact&deck_id=…`.
- **Fact-only** tags appear in `?used_on=fact&deck_id={id}` for that deck, not in `?used_on=deck`.
- **`unused`** is only valid with `used_on=fact` and `deck_id`. Invalid `used_on` / `unused` → **400** (`invalid used_on filter` / `invalid unused filter`). Misplaced `unused` → **400** `unused is only valid with used_on=fact and deck_id`.

**Example (deck picker):**

```http
GET /api/tags?used_on=deck HTTP/1.1
Authorization: Bearer <token>
Accept: application/json
```

**Per-entity lists** (exact associations on one deck or one fact):

| Goal | Endpoint |
|------|----------|
| Tags on one deck | `GET /api/decks/{id}/tags` |
| Tags on one fact | `GET /api/decks/{id}/facts/{factId}/tags` |
| All facts with a tag (cross-deck) | `GET /api/tags/{tagId}/facts` |
| Facts with nested `tags` (bulk) | `GET /api/decks/{id}/facts` |

### Get one tag

**Endpoint:** `GET /api/tags/{tagId}`

**Response:** `{ id, name, description }` under `data.tag`, with `meta.msg`. Usage fields (`deck_count`, `fact_count`, `used_on`) are only on `GET /api/tags` list items.

### Update a tag

**Endpoint:** `PATCH /api/tags/{tagId}`

Optional fields (omit what you do not want to change):

```json
{
  "name": "Renamed Tag",
  "description": "Updated note"
}
```

**Response:** `data.tag` with the updated tag.

### Delete a tag

**Endpoint:** `DELETE /api/tags/{tagId}`

Removes the tag, its name index entry, and all **deck** and **fact** associations for that tag.

**Response:**

```json
{
  "data": { "decks_untagged": 3 },
  "meta": { "msg": "Tag deleted successfully" }
}
```

(`decks_untagged` counts decks that had this tag on the forward index before deletion.)

### Associate a tag with a deck

**Endpoint:** `PUT /api/decks/{id}/tags/{tagId}`

No request body. Requires you to own the deck and the tag. Idempotent if already associated.

**Response:** `data.tags` is the **full** set of tags on the deck **after** this association (same shape as `GET /api/decks/{id}/tags`). Example after adding one tag when the deck already had two others:

```json
{
  "data": {
    "tags": [
      { "id": "a1b2c3d4", "name": "GRE", "description": "" },
      { "id": "m9n8p7q6", "name": "Verbal", "description": "" },
      { "id": "Kt8QmNz2", "name": "Vocabulary", "description": "Core words" }
    ]
  },
  "meta": { "msg": "Tags updated successfully" }
}
```

### Remove a tag from a deck

**Endpoint:** `DELETE /api/decks/{id}/tags/{tagId}`

**Response:** same envelope as the PUT above (`data.tags` = tags remaining on the deck).

### List tags on a deck

**Endpoint:** `GET /api/decks/{id}/tags`

**Response:** same `data.tags` array as PUT/DELETE. Example with multiple tags on one deck:

```json
{
  "data": {
    "tags": [
      { "id": "a1b2c3d4", "name": "GRE", "description": "" },
      { "id": "m9n8p7q6", "name": "Verbal", "description": "" },
      { "id": "Kt8QmNz2", "name": "Vocabulary", "description": "Core words" }
    ]
  },
  "meta": { "msg": "Tags retrieved successfully" }
}
```

### Associate a tag with a fact

**Endpoint:** `PUT /api/decks/{id}/facts/{factId}/tags/{tagId}`

No body. The tag must already exist (`POST /api/tags`). Fact must belong to the deck.

**Response:** full tag list for that fact after the `PUT` (multiple tags possible):

```json
{
  "data": {
    "tags": [
      { "id": "Kt8QmNz2", "name": "verb", "description": "Part of speech" },
      { "id": "r5s6t7u8", "name": "hard", "description": "" }
    ]
  },
  "meta": { "msg": "Tags updated successfully" }
}
```

### Remove a tag from a fact

**Endpoint:** `DELETE /api/decks/{id}/facts/{factId}/tags/{tagId}`

**Response:** same as PUT (`data.tags` for that fact).

### List tags on a fact

**Endpoint:** `GET /api/decks/{id}/facts/{factId}/tags`

**Response:** same `data.tags` shape (optional lightweight alternative to loading the full fact). Example with two tags:

```json
{
  "data": {
    "tags": [
      { "id": "Kt8QmNz2", "name": "verb", "description": "Part of speech" },
      { "id": "r5s6t7u8", "name": "hard", "description": "" }
    ]
  },
  "meta": { "msg": "Tags retrieved successfully" }
}
```

### List facts that have a tag

**Endpoint:** `GET /api/tags/{tagId}/facts`

**Response:** every fact (across your decks) that has this tag—multiple rows are common:

```json
{
  "data": {
    "facts": [
      { "deck_id": "dk7xm2n9pq4w", "fact_id": "f4k2m9x1" },
      { "deck_id": "dk7xm2n9pq4w", "fact_id": "n3p4q5r6" },
      { "deck_id": "ab12cd34ef56", "fact_id": "s7t8u9v0" }
    ]
  },
  "meta": { "msg": "Facts retrieved successfully" }
}
```

---

## 5. Cards

### Add a card for an existing fact (e.g. reversed)

By default there is **one card per fact**. To add a second card for a fact (e.g. a reversed card so the back side is shown first), use **POST /api/decks/{id}/card** with body `fact_id` and `template`. This is a separate endpoint from adding facts.

**Endpoint:** `POST /api/decks/{id}/card`

**Parameters:**

- `id`: your deck ID

**Request Body:**

```json
{
  "fact_id": "x9k2m4np",
  "template": [[1], [0]]
}
```

- **`fact_id`** (required): The fact's ID (from `GET /api/decks/{id}/facts` or the add-facts response).
- **`template`** (required): `[[front indices], [back indices]]` defining how the card shows the fact's entries. For a 2-entry fact: `[[0],[1]]` = front entry 0, back entry 1; `[[1],[0]]` = reversed. All indices must be in `0..(n-1)`, disjoint, and cover every entry. The backend returns 400 if this exact template already exists for another card of this fact.
- **`operation`** (optional): `append`, `prepend`, `shuffle`, or `spread` — where to place the new card among unseen cards. Default is `append`.

**Response:**

```json
{
  "data": {
    "card_id": "n3w4c5a6"
  },
  "meta": {
    "msg": "Card added successfully"
  }
}
```

---

### Get Next Urgent Card

**Endpoint:** `GET /api/decks/{id}/card`

**Query (optional):**

| Query    | Description |
|----------|-------------|
| `tag_id` | Tag ID. When provided, next-card selection only considers cards whose `fact_id` belongs to facts tagged with this tag in the same deck. |
| `mode`   | `due`, `ahead`, `again` or `unseen`: which cards to study, see [Study modes](#study-modes). Can be combined with `tag_id`. When omitted, the most urgent card is returned even if it is not due. |

Example: `GET /api/decks/{id}/card?tag_id=Kt8QmNz2&mode=due`

**Parameters:**

- `id`: `a1b2c3d4e5f6` (your deck ID)

**Response shape:** Returns the **most urgent** card as `data.card` and, when a second eligible (non-hidden) card exists, the **second-most urgent** as `data.next_card`. `data.urgency` is the primary card’s urgency; `next_card` includes its own `urgency` field. `front` and `back` are arrays of **entry objects** in **template order** (one object per fact entry index on that side). Each object matches a fact **entry**: optional **`field`** (label) and optional **`text`**, **`audio`**, **`image`**, **`video`**, **`json`** string keys (omitted when empty). When present, **`field`** comes from the deck’s **`fields`** list (`fields[i]` for entry index `i`); if the deck has fewer names than entries, some objects may omit `field`. Text and its pronunciation clip are explicit siblings on the same object (e.g. `"text": "Hello"` and `"audio": "https://.../api/media/…"`). For media keys, values are **full media URLs** when the server can determine a base URL. Use each URL with the same `Authorization: Bearer <token>` to download the file.

**`meta` (every successful response, also when no card is returned):** computed from the whole deck, even with `tag_id`.

| Field | Meaning |
| ----- | ------- |
| `latest_review` | Unix seconds of the last review in the deck. Omitted when it was never reviewed. |
| `postpone_suggested` | `true` when the user should be offered to [postpone reviews](#postpone-reviews): at least `3 * rate` cards due and at least 3 days since the last review, and skipping time would lower that number. Omitted otherwise. |
| `days_away` | Full days since the last review, at least 3. Only with `postpone_suggested`. |

**`review_count`** (on `card` and `next_card`, and on each card of the card list) is how often the card was reviewed, early reviews included. Sending the card’s latest review again (same `last_review`), also with another `interval` to correct the answer, does not count, here or in the deck’s review totals, unless that time is in the future: it is stored as the time of each request. Hiding and postponing do not count. Reviews made before the field existed are not included.

#### Study modes

An **unseen** card has `due_date - last_review == 1`; any other card is **seen**. A card is **due** when `due_date <= now`.

| `mode` | Cards | Order |
| ------ | ----- | ----- |
| `due` | Due cards | Urgency, highest first |
| `ahead` | Due cards, and seen cards not due yet that were last reviewed at least 12 hours ago | Due cards first, then urgency, highest first |
| `again` | Due cards and all other seen cards | Due cards first, then urgency, highest first |
| `unseen` | Unseen cards that are not due yet | `due_date`, earliest first |

- Ties go to the smaller card id. `next_card` is the second card in the same mode.
- Hidden cards are never returned. Corrupt cards (`due_date <= last_review`) are skipped, while without a `mode` they give **400**.
- The request does not change the card. Without a `mode`, a returned card with a future `last_review` is saved with `last_review` set to now.
- When the mode has no cards, `card` is an empty array.

With `mode=due` and no due card, `meta.more` holds what can be studied next:

```json
{
  "data": { "card": [] },
  "meta": {
    "msg": "No cards due",
    "latest_review": 1765360800,
    "more": { "unseen": 34, "ahead": 12, "seen": 30, "deck_due": 45, "deck_unseen": 84, "next_due_in": 480 }
  }
}
```

| Field | Meaning |
| ----- | ------- |
| `unseen` | Unseen cards that are not due yet, within `tag_id` if set |
| `ahead` | Seen cards that `mode=ahead` would return, within `tag_id` if set |
| `seen` | All seen cards, including those in `ahead`, within `tag_id` if set |
| `deck_due` | Due cards in the whole deck, ignoring `tag_id` |
| `deck_unseen` | Unseen cards that are not due yet in the whole deck, ignoring `tag_id` |
| `next_due_in` | Seconds until the next card is due, at least 1, within `tag_id` if set |

`meta.more` is omitted when the deck or tag has no cards, or only hidden or corrupt ones. Use this, not `msg`, to tell "nothing to study" from "nothing due".

Each JSON example below has a matching integration test in [`api/tests/integration/card_test.go`](https://github.com/otus-io/retentio-backend/blob/main/api/tests/integration/card_test.go): `TestGetNextCard` (with field names from the deck) and `TestNextCardUrgencySelection` (no field names when deck labels are missing/short, text+audio+image, multi-front, front-only, split template `[[0,1],[2,3]]`, full URL host, and `next_card` ranking).

**Response (no field names):**

```json
{
  "data": {
    "card": {
      "id": "k7m2n9p1",
      "fact_id": "a3b4c5d6",
      "template": [[0], [1]],
      "last_review": 1763269700,
      "due_date": 1763269800,
      "hidden": false,
      "created_at": 1763269600,
      "review_count": 3,
      "front": [{ "text": "Apple" }],
      "back": [{ "text": "苹果" }]
    },
    "urgency": 1.0,
    "next_card": {
      "id": "cardB",
      "fact_id": "factB",
      "template": [[0], [1]],
      "last_review": 1763269600,
      "due_date": 1763269900,
      "hidden": false,
      "created_at": 1763269500,
      "review_count": 3,
      "front": [{ "text": "Book" }],
      "back": [{ "text": "书" }],
      "urgency": 0.5
    }
  },
  "meta": {
    "msg": "Next urgent card retrieved successfully"
  }
}
```

**Response (with field names):**

```json
{
  "data": {
    "card": {
      "id": "xyz12345",
      "fact_id": "x9k2m4np",
      "template": [[0], [1]],
      "last_review": 1763269701,
      "due_date": 1763269702,
      "hidden": false,
      "created_at": 1763269700,
      "review_count": 3,
      "front": [{ "field": "Word", "text": "Apple" }],
      "back": [{ "field": "Translation", "text": "苹果" }]
    },
    "urgency": 2.598
  },
  "meta": {
    "msg": "Next urgent card retrieved successfully"
  }
}
```

**Response (one entry with text + audio + image):**

```json
{
  "data": {
    "card": {
      "id": "m8n9p0q1",
      "fact_id": "e7f8g9h0",
      "template": [[0], [1]],
      "last_review": 1763269700,
      "due_date": 1763269800,
      "hidden": false,
      "created_at": 1763269600,
      "review_count": 3,
      "front": [
        {
          "field": "Word",
          "text": "Hello",
          "audio": "https://api.example.com/api/media/aud001",
          "image": "https://api.example.com/api/media/img002"
        }
      ],
      "back": [{ "field": "Translation", "text": "你好" }]
    },
    "urgency": 1.0
  },
  "meta": {
    "msg": "Next urgent card retrieved successfully"
  }
}
```

**Response (multiple entries on front — e.g. two example sentences with text + audio each):**

```json
{
  "data": {
    "card": {
      "id": "k7m2n9p1",
      "fact_id": "a3b4c5d6",
      "template": [[0, 1], [2]],
      "last_review": 1763269700,
      "due_date": 1763269800,
      "hidden": false,
      "created_at": 1763269600,
      "review_count": 3,
      "front": [
        {
          "field": "Example",
          "text": "First sentence.",
          "audio": "https://api.example.com/api/media/aud001"
        },
        {
          "field": "Example",
          "text": "Second sentence.",
          "audio": "https://api.example.com/api/media/aud002"
        }
      ],
      "back": [{ "field": "Translation", "text": "翻译" }]
    },
    "urgency": 1.0
  },
  "meta": {
    "msg": "Next urgent card retrieved successfully"
  }
}
```

**Front-only card (template with empty back, e.g. `[[0], []]`):**

```json
{
  "data": {
    "card": {
      "id": "p4q5r6s7",
      "fact_id": "w1x2y3z4",
      "template": [[0], []],
      "last_review": 0,
      "due_date": 1763269800,
      "hidden": false,
      "created_at": 1763269600,
      "review_count": 3,
      "front": [{ "field": "Question", "text": "Only front text" }],
      "back": []
    },
    "urgency": 1.0
  },
  "meta": { "msg": "Next urgent card retrieved successfully" }
}
```

**Card with multiple entries and media (template [[0, 1], [2, 3]]; media keys hold full URLs):**

```json
{
  "data": {
    "card": {
      "id": "m8n9o0p1",
      "fact_id": "f2a3b4c5",
      "template": [
        [0, 1],
        [2, 3]
      ],
      "last_review": 1763269700,
      "due_date": 1763269800,
      "hidden": false,
      "created_at": 1763269600,
      "review_count": 3,
      "front": [
        { "field": "Front", "text": "Word" },
        {
          "field": "Pronunciation",
          "audio": "https://api.retentio.app:8443/api/media/abc123"
        }
      ],
      "back": [
        {
          "field": "Picture",
          "image": "https://api.retentio.app:8443/api/media/def456"
        },
        {
          "field": "Clip",
          "video": "https://api.retentio.app:8443/api/media/vid789",
          "text": "Translation"
        }
      ]
    },
    "urgency": 1.2
  },
  "meta": { "msg": "Next urgent card retrieved successfully" }
}
```

> Save the `card.id` — you'll need it when updating the card (step 6).

---

### Review a Card

After viewing a card, you need to update its interval based on how well you remembered it.

**Endpoint:** `PATCH /api/decks/{id}/card`

**Parameters:**

- `id`: `a1b2c3d4e5f6` (your deck ID)

**Request Body:**

```json
{
  "card_id": "xyz12345",
  "interval": 600,
  "last_review": 1763272400
}
```

> Use `card.id` from the GET response as `card_id`.
> `last_review` is a UTC Unix timestamp in seconds — typically
> `Math.floor(Date.now() / 1000)` on the client.

<!-- -->

> 💡 **Calculating min and max interval (client-side):**
>
> The server stores only `last_review` and `due_date` on each
> card. The frontend must derive the current interval and compute
> the allowed range before submitting. Do not send both `interval`
> and `hidden` in the same request.
>
> **Step 1 — Derive the current interval:**
>
> ```text
> current_interval = due_date - last_review
> if current_interval < 600:
>     current_interval = 600
> ```
>
> Short intervals (including the 1-second unseen-card marker) are floored to
> 600 seconds before computing urgency and the ruler range.
>
> **Step 2 — Compute urgency:**
>
> ```text
> urgency = (now - last_review) / current_interval
> ```
>
> A first review cannot be early: for an unseen card (`due_date - last_review == 1`),
> always use `urgency = 1`, whether its `last_review` is in the past or the future.
>
> **Step 3 — Compute min, max, and default interval:**
>
> When the card is overdue (`urgency >= 1`):
>
> ```text
> min_interval = current_interval × 0.5
> max_interval = current_interval × 4.0
> def_interval = current_interval × 2.0
> ```
>
> When the card is not yet due (`urgency < 1`):
>
> ```text
> min_interval = current_interval × ((0.5 - 1) × urgency + 1)
> max_interval = current_interval × ((4.0 - 1) × urgency + 1)
> def_interval = current_interval × ((2.0 - 1) × urgency + 1)
> ```
>
> The slider default is `def_interval` (not the midpoint of min and max).
>
> **Step 4 — Validate before sending:**
>
> The frontend must verify that the chosen `interval` satisfies
> `min_interval <= interval <= max_interval` before sending
> the PATCH request.

**Response:**

```json
{
  "data": {
    "last_review": 1763272400,
    "due_date": 1763273000,
    "new_interval": 600
  },
  "meta": {
    "msg": "Card interval updated successfully"
  }
}
```

---

### Hide a Card

If you want to temporarily hide a card from reviews:

**Endpoint:** `PATCH /api/decks/{id}/card`

**Parameters:**

- `id`: `a1b2c3d4e5f6`

**Request Body:**

```json
{
  "card_id": "xyz12345",
  "hidden": true
}
```

**Response:**

```json
{
  "data": {
    "hidden_status": true
  },
  "meta": {
    "msg": "Card visibility updated successfully"
  }
}
```

---

### Delete a Card

Permanently remove a single card from a deck. The fact and any other cards for that fact (e.g. a sibling/reversed card) are unchanged.

**Endpoint:** `DELETE /api/decks/{id}/cards/{cardId}`

**Parameters:**

- `id`: deck ID (e.g. `a1b2c3d4e5f6`)
- `cardId`: card ID (from get-next-card response or card stats)

**Request Body:** None.

**Response:**

```json
{
  "data": {
    "card_id": "xyz12345"
  },
  "meta": {
    "msg": "Card deleted successfully"
  }
}
```

### Get card stats

**Endpoint:** `GET /api/decks/{id}/cards`

**Query (optional):**

| Query        | Description |
|--------------|-------------|
| `tag_id`     | Tag ID. When provided, only cards whose `fact_id` belongs to facts tagged with this tag **in the same deck** are included in all counts/lists. |
| `stats_only` | If `true` (or `1`), omit `cards` and return `stats` only. Default is the full `{ stats, cards }` payload. |
| `utc_offset` | Time zone for `stats.total_reviews_today`, see [Reviews by day](#reviews-by-day). |

Example: `GET /api/decks/{id}/cards?tag_id=Kt8QmNz2&stats_only=true`

**Response** (default — `stats` and `cards`):

```json
{
  "data": {
    "stats": {
      "cards_count": 20,
      "facts_count": 10,
      "unseen_cards": 5,
      "reviewed_cards": 15,
      "remembered_cards": 5,
      "due_cards": 7,
      "hidden_cards": 3,
      "new_cards_today": 4,
      "last_reviewed_at": 1710000000
    },
    "cards": [
      {
        "id": "cd1ef2gh",
        "fact_id": "h1d2e3n4",
        "template": [[0], [1]],
        "last_review": 1710000000,
        "due_date": 1710500000,
        "hidden": true,
        "created_at": 1709000000,
        "review_count": 12
      }
    ]
  },
  "meta": { "msg": "Card stats retrieved successfully" }
}
```

**Response** (`stats_only=true` — `cards` omitted):

```json
{
  "data": {
    "stats": {
      "cards_count": 20,
      "facts_count": 10,
      "unseen_cards": 5,
      "reviewed_cards": 15,
      "remembered_cards": 5,
      "due_cards": 7,
      "hidden_cards": 3,
      "new_cards_today": 4,
      "last_reviewed_at": 1710000000
    }
  },
  "meta": { "msg": "Card stats retrieved successfully" }
}
```

### Reviews by day

**Endpoint:** `GET /api/decks/{id}/reviews/by-day`

**Who:** Deck owner (source or imported). Counts are **per deck ID** — an importer’s histogram is on their import deck; the author’s is on the source deck. They are not merged.

**Purpose:** Activity histogram for charts. Returns a **dense** calendar-day series (UTC unless `utc_offset` is set) ending today (inclusive). Days with no reviews still appear with `count: 0`. Written when a card interval is updated (`PATCH /api/decks/{id}/card` with `interval`); visibility updates do not count. A review counts on the day of its `last_review`, even when it is uploaded later. Same counters as `stats.total_reviews` / `stats.total_reviews_today`.

**Query:**

| Query  | Description |
|--------|-------------|
| `days` | Number of calendar days ending today. Default **7**. Range **1–366**. Omit for the default. |
| `utc_offset` | Client time zone as minutes east of UTC, e.g. `480` for UTC+8 or `-300` for UTC-5. Default **0**. Range **-720 to 840**. |

**Days at a `utc_offset`:**

- One offset applies to the whole range, so days on the other side of a daylight-saving change are shifted by an hour.
- Reviews are stored per UTC hour. For offsets that are not whole hours (e.g. `330`), reviews in the hour that contains local midnight count toward the earlier day.
- Reviews recorded before hourly storage was added stay on their UTC date.

Example: `GET /api/decks/{id}/reviews/by-day?days=7`

**GET — success (200):**

```json
{
  "data": {
    "days": [
      { "day": "20260906", "count": 0 },
      { "day": "20260907", "count": 4 },
      { "day": "20260908", "count": 11 },
      { "day": "20260909", "count": 0 },
      { "day": "20260910", "count": 7 },
      { "day": "20260911", "count": 15 },
      { "day": "20260912", "count": 3 }
    ],
    "timezone": "UTC"
  },
  "meta": { "msg": "ok" }
}
```

| Field | Meaning |
|-------|---------|
| `days` | Oldest → newest. Length equals `days` query (or 7). |
| `days[].day` | Date `YYYYMMDD` in `timezone` |
| `days[].count` | Review events that day (`0` if none stored) |
| `timezone` | `"UTC"`, or the requested offset, e.g. `"UTC+08:00"` |

| Status | Typical `msg` |
|--------|----------------|
| **400** | `days must be between 1 and 366`, `utc_offset must be between -720 and 840 minutes` |
| **403** | `Not authorized to access this deck` |
| **404** | `Deck not found` |
| **500** | `Error retrieving deck`, `Error parsing deck data`, `Error retrieving review stats` |

---

## 6. Media (Audio / Images)

You can attach audio, images, and video to facts. Each **entry** object uses string values for media IDs on keys `audio`, `image`, `video`, and `json` (not bracket markers in JSON).

**Size limits:** Images max **5 MB**; audio and video max **20 MB** each. Env overrides: `MEDIA_MAX_SIZE_IMAGE`, `MEDIA_MAX_SIZE_VIDEO`, `MEDIA_MAX_SIZE_AUDIO`.

**Formats:** Supported input: image (JPEG, PNG, GIF, HEIC, HEIF, WebP), audio (MPEG/MP3, WAV, OGG, MP4/AAC), video (MP4, QuickTime, WebM), and JSON (`application/json`). Files are stored as uploaded without transcoding. Download returns the stored file (binary).

### Upload media

**Endpoint:** `POST /api/media` — multipart/form-data.

| Field       | Required | Description                                                                                                                            |
| ----------- | -------- | -------------------------------------------------------------------------------------------------------------------------------------- |
| `file`      | Yes      | The media file (image, audio, or video).                                                                                               |
| `client_id` | No       | Client-generated ID for idempotent upload: 10–64 chars of `[A-Za-z0-9_-]`, else **400**. Generate it from a secure random source: it becomes the media ID, which any signed-in user may read. If the media already exists for this user, the server returns 201 with the existing record. |

**Type detection:** the server sniffs the file bytes; the part `Content-Type` is not trusted on its own. Ogg is stored as
`audio/ogg` and WAV as `audio/wav`. MP4 and WebM files are stored as `audio/mp4` / `audio/webm` when the ftyp brand is
`M4A`/`M4B` or the part `Content-Type` is `audio/*` (send it for recordings); otherwise as `video/mp4` / `video/webm`.

**Response:**

```json
{
  "data": {
    "id": "abc1234def0",
    "owner": "swagger",
    "filename": "pronunciation.mp3",
    "mime": "audio/mpeg",
    "size": 51200,
    "checksum": "sha256:e3b0c44298fc1c149afbf4c8996fb924",
    "created_at": 1704067200
  },
  "meta": { "msg": "media uploaded" }
}
```

### List media

**Endpoint:** `GET /api/media` — returns the current user's media (paginated).

| Query    | Description                                                                   |
| -------- | ----------------------------------------------------------------------------- |
| `since`  | Optional. Unix timestamp (number); return only media created after this time. |
| `limit`  | Optional. Max items (default 50, max 200).                                    |
| `offset` | Optional. Number of items to skip (default 0).                                |

**Response:**

```json
{
  "data": [
    {
      "id": "abc1234def0",
      "owner": "swagger",
      "filename": "pronunciation.mp3",
      "mime": "audio/mpeg",
      "size": 51200,
      "checksum": "sha256:e3b0c44298fc1c149afbf4c8996fb924",
      "created_at": 1704067200
    }
  ],
  "meta": { "count": 1, "has_more": false }
}
```

### Get media metadata

**Endpoint:** `GET /api/media/{id}/meta`

Returns metadata only (id, owner, filename, mime, size, checksum, created_at), no file body. Any authenticated user can read it (see **Access** below): without `v` for the working copy, or with a positive **`?v=`** for that published version.

### Download media

**Endpoint:** `GET /api/media/{id}`

Returns the media file (binary) by ID. Requires `Authorization: Bearer <token>`. Response headers include `Content-Type`, `Content-Length`, and `ETag` (same as `checksum`). Send `If-None-Match: <ETag>` to get `304 Not Modified` when the file is unchanged. The **Get Next Card** response puts full URLs in the `audio`, `image`, and `video` fields of each front/back entry (e.g. `https://api.retentio.app:8443/api/media/{id}`); use that URL with the same auth header to load the file.

**Access:** Any authenticated user may read any media (file and `/meta`) by ID; the unguessable ID is the capability. Upload, update and delete stay owner-only. Without `v` the working copy is served; pass **`?v=<version>`** (positive) for immutable published bytes. Import-deck card responses include the pinned `?v=` in media URLs automatically.

### Download media in batch

**Endpoint:** `POST /api/media/batch`

Downloads up to 500 files in one response, for offline deck downloads. Each item gets the same access rule as
**Download media**: the working copy without `v`, or published version `v`.

**Request:**

```json
{
  "items": [
    { "id": "eloc-44obppwy-2-24285-564681508124", "v": 4 },
    { "id": "my-own-media-id" }
  ]
}
```

**Response:** `200` with `Content-Type: multipart/mixed; boundary=...`, one part per item in request order. Every
part has `X-Media-Id`, `X-Media-Version` (only when `v` was sent) and `X-Media-Status`:

- `200`: the part body is the file, with `Content-Type` and `Content-Length`.
- `404`: empty part (the media or its file is missing).

A body that ends without the closing boundary was cut short (a file failed mid-copy); keep the complete parts and
request the rest again. `400` when the body is not JSON, `items` is empty or holds more than 500 entries, an `id` is
empty, or a `v` is not positive.

### Delete media

**Endpoint:** `DELETE /api/media/{id}`

**Response:**

```json
{
  "data": { "msg": "media deleted" }
}
```

### Using media in facts

Each entry is an object with optional `text`, `audio`, `image`, `video`. Use a dedicated entry for media (e.g. `{ "audio": "abc123" }`) or combine with text in one entry (e.g. `{ "text": "Example sentence.", "audio": "ex1id" }`) so the audio is clearly for that sentence. Use optional `template` for custom front/back layout per fact; omit for default (front = first entry, back = rest).

For full design (upload, delete, display, sync), see **[Media Upload design doc](media-upload.md)**.

---

## 7. Quality

Two separate stores. Do not mix them:

| Layer | What it measures | Who writes | Per column? |
|-------|------------------|------------|-------------|
| **Quality** | Editorial score + producer `model` (`claude`, `elevenlabs`, `human`, …) | Source **owner** or import **owner** `PUT` | Yes (`entries["0"].text` / `.audio`) |
| **Contributions** | Importer proposals and issue reports to the author inbox | Importer `POST …/contributions/…`; author accept/resolve | `fact_edit` freezes overlay; `report` is message-only |

Quality is not study content and is not published. Contributions never include `type` in the body (route sets it). Design notes: [`fact-quality.md`](fact-quality.md), [`import-local-overlays-contributions.md`](import-local-overlays-contributions.md).

### Quality catalog

**Endpoint:** `GET /api/decks/{id}/quality`

**Who:** Deck owner on a **source** or **imported** deck (`Authorization: Bearer <token>`).

**Purpose:** Browse stored editorial quality as a **regen queue** — facts whose entry aspects match the filter, worst scores first. Per-fact write/read/clear is [Fact quality](#fact-quality). Importer proposals are [Contributions (quality-related)](#contributions-quality-related). Design notes: [`fact-quality.md`](fact-quality.md).

Facts with **no** quality record, or with no matching aspects, are omitted. An empty `items` array is still **200**. Each returned item is flat (`fact_id`, `entries`, `updated_at`) — no nested `quality` wrapper. Matching items keep **only** matching indexes/aspects.

**Query parameters:**

| Parameter | Default | Description |
|-----------|---------|-------------|
| `max_score` | *(omit = every stored aspect)* | Keep aspects scored **≤** this integer (**1–10**). |
| `entry` | *(every index)* | Only this entry index (non-negative integer; canonicalized, so `02` matches `"2"`). |
| `aspect` | *(text and audio)* | Only `text` or `audio`. |
| `model` | *(every model)* | Only aspects whose `model` equals this string (trimmed; case-sensitive). |
| `limit` | `50` | Page size in **facts** that have ≥1 matching entry (max **200**; non-positive values fall back to 50). |
| `offset` | `0` | Facts to skip after sort (negative/invalid → `0`). |

Example: `GET /api/decks/a1b2c3d4e5f6/quality?max_score=2&aspect=audio&model=elevenlabs&limit=50&offset=0`

**Matching:** an aspect matches when its `score` is ≤ `max_score` (if set) and it passes `entry` / `aspect` / `model`. An entry index is included if it has at least one matching aspect. Sort: lowest matching aspect score, then `fact_id`. That minimum is for ordering only and is not returned.

Example for `max_score=2` on one fact:

| Stored | Returned `entries` |
|--------|-------------------|
| `0.audio=1`, `2.text=1`, `2.audio=3` | `"0": { audio: 1 }`, `"2": { text: 1 }` — not `2.audio` (3) |
| `2.text=4`, `2.audio=5` | fact omitted |
| no quality key | omitted |

**Success (200):**

```json
{
  "data": {
    "items": [
      {
        "fact_id": "x9k2m4np",
        "entries": {
          "0": { "audio": { "score": 1, "model": "elevenlabs" } },
          "2": { "text": { "score": 1, "model": "claude" } }
        },
        "updated_at": "2026-07-30T01:04:00Z"
      }
    ]
  },
  "meta": {
    "msg": "ok",
    "effective_score": 2,
    "total_entries": 2,
    "has_more": false,
    "limit": 50,
    "offset": 0
  }
}
```

| Field | Meaning |
|-------|---------|
| `fact_id` | Fact id |
| `entries` | Matching entry indexes/aspects only |
| `updated_at` | From the stored quality record (not bumped when shrinking a fact drops indexes) |

| Meta field | Meaning |
|------------|---------|
| `effective_score` | Echo of request `max_score`. **Omitted** when the request had no `max_score`. |
| `total_entries` | Deck-wide count of **matching entry indexes** (not fact count). Here two indexes on one fact → `2`. |
| `has_more` / `limit` / `offset` | Pagination over **facts** in `items` |

This list does **not** include `count` / `total` — use `total_entries` for the matching-index total. Cost tracks deck size (`MGET` of every `fact:{id}:quality` in the deck, then filter/sort), not `limit`; sized for authoring decks in the low thousands of facts.

**Errors:**

| Status | Typical `msg` |
|--------|----------------|
| **403** | `Not authorized to access this deck` |
| **400** | `max_score must be between 1 and 10` |
| **400** | `entry must be a non-negative integer` |
| **400** | `aspect must be text or audio` |
| **404** | `Deck not found` |
| **500** | `Error retrieving quality`, `Error retrieving deck`, `Error parsing deck data` |

### Quality stats

**Endpoint:** `GET /api/decks/{id}/quality/stats`

**Who:** Deck owner on a **source** or **imported** deck.

**Purpose:** QA progress header (human-verified aspect/fact counts) and server-stored resume cursor (`last_fact_id`). Counts are computed from fact entries plus stored quality; on imported decks, entry shapes come from the **pinned snapshot**. Design notes: [`fact-quality.md`](fact-quality.md).

**GET — success (200):**

```json
{
  "data": {
    "verified_aspects": 12,
    "total_aspects": 40,
    "verified_facts": 3,
    "total_facts": 10,
    "last_fact_id": "abc12345",
    "last_fact_updated_at": "2026-08-28T20:53:00Z",
    "cursors": { "0": "abc12345", "2": "def67890" }
  },
  "meta": { "msg": "ok" }
}
```

| Field | Meaning |
|-------|---------|
| `verified_aspects` / `total_aspects` | Human/10 scoreable text/audio aspects vs all non-empty text/audio fields. Only sign-offs by the deck owner count (imports: also the source author); an import's local facts are excluded |
| `verified_facts` / `total_facts` | Facts fully human-verified vs facts with ≥1 scoreable aspect |
| `last_fact_id` | Legacy deck-wide QA resume cursor; omitted when unset |
| `cursors` | Per-column resume map (`"0"` → fact id); omitted when empty |
| `last_fact_updated_at` | UTC RFC3339 when cursor was last written |

**`PUT …/facts/{factId}/quality`** sets `last_fact_id` to that fact on success (no separate stats write needed). Optional body `columns` advances those per-column cursors (forward-only). Cursors are kept for older clients; new QA walks use `GET /api/decks/{id}/facts/ids?unverified_columns=0,2` instead, which lists (ascending) only facts with a text/audio aspect in those columns that no trusted signer has verified. Fields another reviewer has already verified and sent to the author (an **open** `qa_review` from someone other than the caller, sent on each sign-off) count as covered too, so a fact drops out of other walks once one reviewer has signed it off; two reviewers on the same fact at the same moment can still both see it. If the author dismisses that request, its facts return to everyone's walk. Column indexes outside the deck's `fields` → **400** `unverified_columns must be deck field indexes`.

**Sign-offs (`by`):** every `model: human` aspect stores its signer in `by`. On PUT, echoing the stored `by` of an unchanged sign-off keeps it; any other human aspect is stamped with the caller. On imported decks the source author's sign-offs survive an importer's PUT. Another signer's sign-off that the body omits or echoes unchanged is always kept; only the caller's own sign-offs are withdrawn by omitting them. When the body re-signs or re-scores it, the author on the source deck wins; an importer wins only if it no longer counts (it is not in that importer's open `qa_review`, or no longer matches the author's content). Each fresh human sign-off also stores a server-assigned `fingerprint` of the content the signer saw (client values are ignored); an echoed sign-off keeps its stored one. Accepting a `fact_add` / `fact_edit` contribution or a `qa_review` signs off what it changed in the **contributor's** username (`by`), and records the accepting author in a server-assigned `accepted_by` (omitted when they are the same person; client values are ignored). A sign-off counts for a deck's owner when either name is the owner; editing a source fact clears the sign-offs of the text/audio it changed.

| Status | Typical `msg` |
|--------|----------------|
| **403** | `Not authorized to access this deck` |
| **404** | `Deck not found` |
| **500** | `Error retrieving quality stats`, `Error saving quality stats` |

Related routes (details in the subsections below):

| Endpoint | Method | Who | Summary |
|----------|--------|-----|---------|
| `/api/decks/{id}/facts/{factId}/quality` | PUT | Deck owner (source or import) | Replace whole quality record. Import: pinned snapshot facts only; indexes validated against snapshot. Sets `verified_by` when any aspect uses `model: human` and `by` per human aspect. On success, advances deck QA `last_fact_id` (see [Quality stats](#quality-stats)). |
| `/api/decks/{id}/facts/{factId}/quality` | GET | Deck owner | One fact; **404** if none stored. Source or imported. |
| `/api/decks/{id}/facts/{factId}/quality` | DELETE | Source owner | Clear quality (ok if missing). |
| `/api/decks/{id}/quality` | GET | Deck owner | This catalog (regen queue). Source or imported. |
| `/api/decks/{id}/contributions/facts/{factId}/edit` | POST | Import owner | `fact_edit` — freeze overlay. **201**. |
| `/api/decks/{id}/contributions/facts/{factId}/add` | POST | Import owner | `fact_add`. **201**. |
| `/api/decks/{id}/contributions/facts/{factId}/tags` | POST | Import owner | `fact_tag_update`. **201**. |
| `/api/decks/{id}/contributions/facts/{factId}/templates` | POST | Import owner | `template_add`. **201**. |
| `/api/decks/{id}/contributions/facts/{factId}/report` | POST | Import owner | `report` (cannot accept). **201**. |
| `/api/decks/{id}/contributions/deck-tags` | POST | Import owner | `deck_tag_update`. **201**. |
| `/api/decks/{id}/contributions/fields/rename` | POST | Import owner | `field_rename`. **201**. |
| `/api/decks/{id}/contributions/description` | POST | Import owner | `description_edit`. **201**. |
| `/api/decks/{id}/contributions/qa-review` | POST | Import owner | `qa_review` — ask the author to adopt QA sign-offs. **201**. |
| `/api/decks/{id}/contributions` | GET | Source owner | Author inbox. Query: `status`, `type`, `reporter`, `fact_id`, `media_type`, `limit`, `offset`. |
| `/api/decks/{id}/contributions/{contributionId}` | PATCH | Source owner | Status `open` / `resolved` / `dismissed`. |
| `/api/decks/{id}/contributions/{contributionId}/accept` | POST | Source owner | Accept into working copy (then [publish](#publish-a-deck)). |
| `/api/decks/{id}/contributions/{contributionId}/qa-review` | GET | Source owner | Live status of a `qa_review`'s sign-offs. |
| `/api/decks/{id}/contributions/{contributionId}/media/{attachmentId}` | GET | Source owner | Download contribution attachment bytes. |

Request/response examples for contributions: [Import overlays & contributions](#import-overlays--contributions). Errors: [Quality errors](#quality-errors) and [Deck sharing](#deck-sharing) under [Error responses reference](#error-responses-reference).

### Fact quality

Editorial scores used to find content worth regenerating (weak examples, bad audio). Not study content and not in publish snapshots. **PUT** is deck owner on a source or imported deck (import: fact must be in the pinned snapshot; entry indexes validated against the snapshot). **GET** / list: deck owner on source or imported decks. **DELETE** remains source-owner only (imported → **400** `fact quality is only available on source decks`). List/filter: [Quality catalog](#quality-catalog). Design notes: [`fact-quality.md`](fact-quality.md).

Each entry index (`"0"`, `"2"`, …, matching the fact's `entries` positions) may score `text` and/or `audio` with `score` **1–10** (1 worst) and `model` (`claude`, `elevenlabs`, `human`, …). Deleting a fact or deck deletes its quality (except deleting a fact from a published deck: importers still have it until they sync, so the record is kept); shrinking `entries` drops scores for indexes that no longer exist. **PUT replaces the whole record**; the server sets `fact_id`, `updated_at`, and `verified_by` (JWT username when any aspect uses `model: human`; omit from request body). On success it also sets the deck's QA resume cursor (`last_fact_id`) to this fact. Optional `columns` (entry indexes) advances those per-column resume cursors to this fact, forward-only — see [Quality stats](#quality-stats). Empty `entries`, missing `text`/`audio` on an index, non-canonical keys (`"02"`), out-of-range indexes, empty `model`, or score outside 1–10 → **400**. On imported decks, facts outside the pinned snapshot → **400** `fact not in pinned snapshot`.

**Endpoint:** `PUT /api/decks/{id}/facts/{factId}/quality`

```json
{
  "entries": {
    "0": { "audio": { "score": 1, "model": "elevenlabs" } },
    "2": {
      "text": { "score": 1, "model": "claude" },
      "audio": { "score": 3, "model": "elevenlabs" }
    }
  },
  "columns": [0, 2]
}
```

**Response `200`:**

```json
{
  "data": {
    "quality": {
      "fact_id": "x9k2m4np",
      "entries": {
        "0": { "audio": { "score": 1, "model": "elevenlabs" } },
        "2": {
          "text": { "score": 1, "model": "claude" },
          "audio": { "score": 3, "model": "elevenlabs" }
        }
      },
      "updated_at": "2026-07-30T01:04:00Z"
    }
  },
  "meta": { "msg": "Quality updated successfully" }
}
```

**Endpoint:** `GET /api/decks/{id}/facts/{factId}/quality` — same `data.quality` shape; `meta.msg` is `Quality retrieved successfully`. **404** `Quality not found` when none stored.

**Endpoint:** `DELETE /api/decks/{id}/facts/{factId}/quality` — `{ "data": { "fact_id": "x9k2m4np" }, "meta": { "msg": "Quality deleted successfully" } }` even when nothing was stored.

Deck-wide list/filter: [Quality catalog](#quality-catalog). Typical errors: [Quality errors](#quality-errors) under [Error responses reference](#error-responses-reference).

### Contributions (quality-related)

Importer **submit** routes use the **import** deck id. Author **inbox** routes use the **source** deck id. Overlay `PATCH`/`POST` facts do **not** create a contribution.

| Internal `type` | Submit route (import id) | Quality effect |
|-----------------|--------------------------|-----------------------------|
| `fact_edit` | `POST …/contributions/facts/{factId}/edit` | Proposed overlay; author can **accept**. Optional `message`, `entry_index`. Dedupe `fact_edit:{factId}`. |
| `report` | `POST …/contributions/facts/{factId}/report` | Message-only; **cannot accept**. No server dedupe. |
| `fact_add` | `POST …/contributions/facts/{factId}/add` | New local fact. |
| `fact_tag_update` / `deck_tag_update` / `template_add` / `field_rename` / `description_edit` | See catalog above | Structure/tags, not scores. |
| `qa_review` | `POST …/contributions/qa-review` | On accept, the author signs off the importer's matching sign-offs. Dedupe `qa_review` per importer. See [QA review request](#qa-review-request). |

**`fact_edit` (QA edits):** overlay must exist and differ from the snapshot. Body does not include `entries` — the server freezes overlay as `proposed_entries`. Full example: [Fact edit (current overlay)](#fact-edit-current-overlay).

**`report` (QA must not use this for “verified”):** body `{ "message": "…" }` (required). Increments `reports` and lowers `p_good`. Full example: [Message-only report](#message-only-report).

**Inbox:** `GET /api/decks/{sourceId}/contributions?type=fact_edit|report&reporter=…`. Accept: `POST …/contributions/{id}/accept` (not for `report`). Resolve/dismiss: `PATCH …/contributions/{id}`. Full examples: [Author contribution inbox](#author-contribution-inbox).

---

## Error responses reference

All JSON API errors use the same envelope — an HTTP status and a string `msg`. A few errors also carry a stable
string `code` for clients to branch on (see [Email verification required](#email-verification-required)):

```json
{ "msg": "Deck not found" }
```

Success responses use `{ "data": …, "meta": … }` instead (see [Response examples reference](#response-examples-reference)).

> **Source of truth:** Handlers in `retentio-backend/api/` (`auth/`, `deck/`). This section reflects the current backend; regenerate or diff against `helpers.Msg("…")` and `RespondWithException` calls when the server changes.

### Shared suggestions

A deck that is not an import gets one grouped inbox item, `type: "shared_suggestion"` (id `shared-{deckId}`, no `reporter`), when a platform signer's verified recording or corrected sentence matches a card. A sign-off that a platform signer accepted on their own deck counts as theirs. A card whose audio a platform signer signed, or whose deck owner accepted the sign-off, is not offered another recording. All routes are owner-only, use the **source** deck id, and refuse imports. `{cid}` must be `shared-{deckId}`. The generic `POST …/{cid}/accept` and `PATCH …/{cid}` return `400` for this type.

| Method | Path | Purpose |
|--------|------|---------|
| `GET` / `PUT` | `/api/decks/{id}/shared-fields` | Read or set `{"suggestions": bool}` (default `true`). `false` stops new entries and hides the item. |
| `GET` | `/api/decks/{id}/contributions/{cid}/shared-suggestions?cursor=&limit=` | Page of open entries (default 20, max 50) with `summary` (`open`, `accepted`, `dismissed`, `withdrawn`) and `next_cursor`. Entries of a signer who is no longer trusted are left out. |
| `GET` | `…/shared-suggestions/audio?fact_id=&label=&aspect=audio&side=before\|after` | Streams the card's current recording or the source's published one. |
| `POST` | `…/shared-suggestions/accept` | Body by scope: `{"scope":"entry","fact_id":"f1","label":"Word","aspect":"audio"}` (all three required), `{"scope":"fact","fact_id":"f1"}`, or `{"scope":"all"}`. Response lists `accepted`, `refreshed` (changed since shown, not applied), `withdrawn` and `failed` entries. |
| `POST` | `…/shared-suggestions/dismiss` | Same body. Returns `{"dismissed": n}`; that content is not offered again for that part. |

Preview items: `fact_id`, `label`, `aspect` (`audio` or `text`), `kind` (`add`, `replace`, or `correct`), `signer`, `source_deck`, `source_deck_name`, `before`/`after` (`audio`, `text`) and, for `correct`, `translation` (the other columns, whose sign-offs accepting removes). Accepting copies the recording into the deck as a new media item, writes the signer's sign-off with `copied_from` (and the source's text sign-off too, when the card's text is exactly the source's and no person has signed it), and marks the deck updated (unpublished). A copied sign-off never makes the card a source.

### HTTP status codes

| Code | Meaning | Typical client action |
| ---- | ------- | --------------------- |
| **400** | Bad request — validation, malformed JSON, business rule | Show `msg` to the user; fix the request |
| **401** | Unauthorized — missing/invalid/revoked JWT | Redirect to login; clear stored token |
| **403** | Forbidden — authenticated but not allowed | Show `msg`; do not retry without permission change |
| **404** | Not found — deck, fact, card, tag, media, user, catalog row | Treat as deleted or invalid ID |
| **409** | Conflict — duplicate resource or illegal state | e.g. username taken, published deck delete, duplicate template |
| **413** | Payload too large — media upload over size limit | Compress or split file |
| **415** | Unsupported media type | Use a supported image/audio/video/JSON format |
| **429** | Too many requests — e.g. repeated password or account actions | Wait and retry |
| **500** | Internal server error | Retry later; log `msg` for support |
| **304** | Not modified — media download (`If-None-Match`) | Use cached bytes (no JSON body) |
| **206** | Partial content — media range download | Use returned byte range (no JSON body) |

Unregistered routes return **404** from the router, typically **without** a JSON `{ "msg" }` body.

### Cross-cutting errors

These appear on many authenticated routes.

| Status | `msg` | When |
| ------ | ----- | ---- |
| **401** | `Authorization token required` | Missing `Authorization` header on a protected route |
| **401** | `Invalid or expired token` | JWT parse/validation failed |
| **401** | `Token has been revoked` | Token was logged out (blacklisted) |
| **401** | `User not found` | JWT username no longer exists in Redis |
| **400** | `Invalid request payload` | Request body is not valid JSON or wrong shape |
| **404** | `Deck not found` | Unknown deck ID or deck not owned by caller |
| **403** | `Not authorized to access this deck` | GET on another user's deck |
| **403** | `Not authorized to modify this deck` | POST/PATCH/DELETE on another user's deck |
| **403** | `Not authorized to delete this deck` | DELETE on another user's deck |
| **403** | `Not authorized` | Sharing routes when caller is not the owner |
| **500** | `Error retrieving deck` | Redis/read failure loading deck |
| **500** | `Error parsing deck data` | Corrupt deck JSON in storage |

### Email verification required

These routes need a verified email. Unverified callers get **403**
`{ "msg": "Email verification required", "code": "email_not_verified" }`; clients should offer
[Resend Verification](#resend-verification). Accounts created before email verification existed count as verified.

- `POST /api/decks/{id}/publish`
- `POST /api/decks/{id}/contributions/facts/{factId}/edit`, `/add`, `/tags`, `/templates`, `/report`
- `POST /api/decks/{id}/contributions/deck-tags`, `/fields/rename`, `/description`, `/qa-review`

---

### Authentication (`/auth/*`)

| Endpoint | Status | `msg` |
| -------- | ------ | ----- |
| `POST /auth/register` | **400** | `Invalid request payload` |
| `POST /auth/register` | **429** | `Please wait a minute before requesting another code` (`send_code` only) |
| | **400** | `Username, password, and email are required`, `Username must be between 2 and 32 characters`, `Username must not contain whitespace`, `Username must not contain @`, `Username may only contain letters, numbers, _ and -`, `Invalid email address`, `Password must be at least 8 characters`, `Password must not contain whitespace`, `Password must be at most 64 characters`, `Password is too long when encoded (contains too many multi-byte characters)` |
| | **409** | `Username already exists` |
| | **500** | `Error checking username`, `Error checking email`, `Could not hash password`, `Error serializing user data`, `Error creating user` |
| `POST /auth/login` | **400** | `Invalid request payload` |
| | **400** | `Username and password are required`, `Username must not contain whitespace` |
| | **401** | `Invalid credentials` |
| | **500** | `Error retrieving user data`, `Error parsing user data`, `Could not generate token` |
| `POST /auth/logout` | **401** | `Authorization token required`, `Invalid or expired token` |
| | **500** | `Error logging out` |
| `POST /auth/forgot-password` | **400** | `Invalid request payload`, `Email is required` |
| | **500** | `Error generating reset token`, `Error storing reset token` |
| `POST /auth/reset-password` | **400** | `Invalid request payload`, `Token and new password are required`, `Password must be at least 8 characters`, `Password must not contain whitespace`, `Password must be at most 64 characters`, `Password is too long when encoded (contains too many multi-byte characters)`, `Invalid or expired reset token`, `User not found for reset token` |
| | **500** | `Error validating reset token`, `Error retrieving user data`, `Error parsing user data`, `Could not hash password`, `Error serializing user data`, `Error resetting password` |

> **`POST /auth/forgot-password`** always returns **200** when the email is unknown (anti-enumeration). No error body in that case. At most one reset email goes to an address per 60 s; a repeat answers the same **200** and sends nothing. Same for **`POST /auth/resend-verification`**.

| `POST /auth/verify-email` | **400** | `Invalid request payload`, `Token is required`, `Invalid or expired verification token`, `Invalid or expired code`, `User not found for verification token` |
| `POST /auth/verify-email` | **409** | `Username already exists; sign up again with another username`, `An account with this email already exists` (register token) |
| `POST /auth/verify-email` | **429** | `Too many attempts. Try again later.` (sign-up codes) |
| `POST /auth/resend-verification` | **400** | `Invalid request payload`, `Email is required` |

---

### Profile

| Endpoint | Status | `msg` |
| -------- | ------ | ----- |
| `GET /api/profile` | **404** | `User not found` |
| | **500** | `Error retrieving user profile`, `Error parsing user data` |
| `DELETE /api/profile` | **400** | `Invalid request payload`, `Password is required` |
| | **401** | `Invalid credentials` |
| | **404** | `User not found` |
| | **429** | `Too many delete attempts. Try again later.` |
| | **500** | `Error deleting account` |
| `PATCH /api/profile/email` | **400** | `Invalid request payload`, `Email and password are required`, `Invalid email address`, `New email matches current email` |
| | **401** | `Invalid credentials` |
| | **404** | `User not found` |
| | **429** | `Too many attempts. Try again later.` |
| | **500** | `Error changing email` |
| `PATCH /api/profile/display-name` | **400** | `Invalid request payload`, `Display name must be between 2 and 32 characters`, `Display name contains characters that are not allowed` |
| | **409** | `Display name is already taken` |
| | **429** | `Display name can be changed once every 7 days` (with `Retry-After`) |
| | **500** | `Error updating display name` |

Also subject to [JWT middleware errors](#cross-cutting-errors).

---

### Decks

| Endpoint | Status | `msg` |
| -------- | ------ | ----- |
| `POST /api/decks` | **400** | `Deck name is required` |
| | **400** | `fields must contain at least one column name` |
| | **400** | `each column name must be non-empty` |
| | **400** | `Rate is required and must be between 1 and 1000` |
| | **400** | `provide either tags or tag_ids, not both` |
| | **400** | `deck description contains invalid characters` |
| | **400** | `deck description must be at most 500 characters` |
| | **400** | `tag id is required` |
| | **400** | `maximum tags per deck reached` |
| | **400** | Tag name validation (`tag name is required`, `tag name contains invalid characters`, `tag name is too long`) |
| | **404** | `tag not found` |
| | **500** | `Error resolving deck tags`, `Error generating deck ID`, `Failed to marshal deck`, `Error creating deck`, `Error preparing deck media storage` |
| `PATCH /api/decks/{id}` | **400** | `Deck name is required` |
| | **400** | `Rate value must be between 1 and 1000` |
| | **400** | `invalid visibility` |
| | **400** | `cannot change visibility after publishing` |
| | **400** | `cannot change visibility on an imported deck` |
| | **400** | `cannot change fields on an imported deck` |
| | **400** | `cannot change name on an imported deck` |
| | **400** | `cannot change description on an imported deck` |
| | **400** | `Rate is required for imported deck updates` |
| | **400** | `deck description contains invalid characters` / `deck description must be at most 500 characters` |
| | **500** | `Error serializing deck data`, `Error loading cards for deck`, `Error rescheduling unseen cards`, `Error updating deck and cards`, `Error updating deck` |
| `DELETE /api/decks/{id}` | **409** | `published decks cannot be deleted` |
| | **500** | `Error loading facts for deck deletion`, `Error cleaning up tags`, `Error deleting deck`, `Error revoking import media grants` |
| `GET /api/decks`, `GET /api/decks/{id}` | **500** | `Error retrieving decks`, `Error retrieving deck data` |

---

### Deck sharing

| Endpoint | Status | `msg` |
| -------- | ------ | ----- |
| `GET /api/decks/catalog` | **500** | `Error listing catalog decks` |
| `GET /api/decks/catalog/{id}` | **404** | `Deck not found in catalog` |
| | **500** | `Error loading catalog deck` |
| `POST /api/decks/{id}/publish` | **400** | `first publish requires visibility public` |
| | **400** | `invalid visibility` |
| | **400** | `cannot change visibility after publishing` |
| | **400** | `cannot publish an imported deck` |
| | **403** | `Not authorized` |
| | **404** | `Deck not found` |
| | **409** | `no changes to publish` |
| | **500** | Other publish failures (raw `err.Error()` in `msg`) |
| `GET /api/decks/{id}/publish-preview` | **400** | `publish preview is only available for source decks` |
| | **403** | `Not authorized` |
| | **404** | `Deck not found` |
| `POST /api/decks/import` | **400** | `source_deck_id is required` |
| | **400** | `maximum number of tags reached`, `maximum tags per deck reached`, `maximum fact tags per deck reached` |
| | **403** | `source deck is not importable`, `source deck has not been published`, `cannot import an imported deck`, `cannot import your own deck` |
| | **404** | `source deck not found` |
| | **409** | `deck already imported` |
| | **500** | Other import failures |
| `GET /api/decks/{id}/updates` | **400** | `updates are only available for imported decks` |
| | **400** | `not an imported deck`, `source deck missing`, … (raw `err.Error()`) |
| `POST /api/decks/{id}/sync` | **400** | `not an imported deck`, `invalid target version`, … (raw `err.Error()`) |
| `POST /api/decks/{id}/contributions/…` (submit) | **400** | `overlay required: fact has no private overlay`, `overlay must differ from snapshot`, `fact_id must be in local_facts`, `add_tags or remove_tags is required`, `proposed_fields length must match pinned fields`, `message is required`, … |
| | **403** | `Not authorized`, `contributions are only available on imported decks` |
| | **404** | `deck not found`, `fact not found`, `source deck not found` |
| `GET /api/decks/{id}/contributions` | **400** | `invalid type filter`, `invalid status filter` |
| | **403** | `Not authorized`, `contribution inbox is only available on source decks` |
| | **404** | `Deck not found` |
| `POST …/contributions/{id}/accept` | **400** | `report cannot be accepted`, `proposed_entries required to accept`, … |
| | **404** | `contribution not found` |
| | **409** | `fact already exists`, … |
| `PATCH …/contributions/{id}` | **400** | `invalid status` |
| | **404** | `contribution not found` |
| | **409** | `cannot reopen media-bearing contribution after cleanup` |

---

### Facts

| Endpoint | Status | `msg` |
| -------- | ------ | ----- |
| | **400** | `Facts array is required` |
| | **400** | `Invalid operation. Supported: append, prepend, shuffle, spread.` |
| | **400** | `Deck rate must be at least 1 to add facts` |
| | **400** | `provide either tags or tag_ids, not both` |
| | **400** | `tag id is required` |
| | **400** | `maximum fact tags per deck reached` |
| | **400** | `maximum number of tags reached`, `maximum tags per deck reached` |
| | **400** | `at least one fact is required` |
| | **400** | `fact {i}: at least one entry is required` |
| | **400** | `fact {i}: at least one entry must have text, audio, image, video, or json` |
| | **400** | `template invalid` |
| | **400** | Tag name validation errors (same rules as `POST /api/tags`) |
| | **404** | `tag not found` |
| | **500** | `Error adding facts and cards`, `Error merging facts into deck` |
| | **400** | `at least one entry must have text, audio, image, video, or json` |
| | **404** | `Fact not found` |
| | **500** | `Error serializing fact data`, `Error rebuilding card template`, `Error retrieving cards`, `Error serializing card data`, `Error serializing deck data`, `Error updating fact` |
| | **404** | `Fact not found` |
| | **500** | `Error removing fact tags`, `Error removing fact from deck`, `Error retrieving cards`, `Error serializing deck data`, `Error deleting fact` |
| `GET /api/decks/{id}/facts`, `GET …/facts/{factId}` | **500** | `Error retrieving facts`, `Error retrieving fact tags`, `Error checking fact existence` |

---

Tag **name** validation (`POST /api/tags`, `PATCH /api/tags/{tagId}`, tag names in deck/fact create payloads):

| Status | `msg` |
| ------ | ----- |
| **400** | `tag name is required` |
| **400** | `tag name contains invalid characters` |
| **400** | `tag name is too long` (max **50** characters) |

### Tag endpoints

| Endpoint | Status | `msg` |
| -------- | ------ | ----- |
| `POST /api/tags` | **400** | `maximum number of tags reached` (1000 per user) |
| | **409** | `tag name already exists` |
| | **500** | `Error checking tags`, `Error checking tag name`, `Error generating tag id`, `Error creating tag`, `Error serializing tag`, `Error saving tag` |
| `GET /api/tags` | **400** | `invalid used_on filter` |
| | **400** | `invalid unused filter` |
| | **400** | `unused is only valid with used_on=fact and deck_id` |
| | **400** | `used_on is required when deck_id is set` |
| | **400** | `deck_id is required when used_on is fact` |
| | **500** | `Error retrieving tags` |
| `GET/PATCH/DELETE /api/tags/{tagId}` | **404** | `tag not found` |
| | **409** | `tag name already exists` (PATCH rename) |
| | **500** | Various `Error retrieving/updating/deleting tag` messages |
| Deck/fact tag `PUT`/`DELETE` | **400** | `maximum tags per deck reached` (deck PUT) |
| | **400** | `maximum fact tags per deck reached` (fact PUT) |
| | **404** | `Deck not found`, `Fact not found`, `tag not found` |
| | **500** | `Error associating tag`, `Error removing tag`, `Error loading tags`, … |

---

### Cards

| Endpoint | Status | `msg` |
| -------- | ------ | ----- |
| `POST /api/decks/{id}/card` | **400** | `fact_id is required` |
| | **400** | `template is required (e.g. [[0],[1]] or [[1],[0]])` |
| | **400** | `invalid template: must be [[front indices], [back indices]] with disjoint indices in 0..{n-1} for this fact ({n} entries)` |
| | **400** | `template already exists for this fact` |
| | **400** | `Invalid operation. Supported: append, prepend, shuffle, spread.` |
| | **400** | `Deck rate must be at least 1 to add facts` |
| | **404** | `Fact not found` |
| | **500** | `Error parsing fact data`, `Error retrieving cards`, `Error generating card ID`, `Error merging card into deck`, `Error serializing card data`, `Error serializing deck data`, `Error adding card` |
| `GET /api/decks/{id}/card` | **400** | `mode must be due, ahead, again or unseen` |
| | **400** | `something went wrong, interval is 0 or negative, try delete fact id: {factId}` (only without `mode`) |
| | **404** | `Fact not found` |
| | **404** | `tag not found` (when `tag_id` query is set) |
| | **500** | `Card template invalid for fact`, `Error updating card in Redis`, `Error retrieving cards`, `Error retrieving facts`, `Error retrieving tag` |
| `PATCH /api/decks/{id}/card` | **400** | `card_id is required` |
| | **400** | `card_id must be a non-empty string` |
| | **400** | `Must include either "interval" or "hidden" field` |
| | **400** | `Cannot send both interval and hidden in the same request` |
| | **400** | `last_review is required with interval updates` |
| | **400** | `last_review is only valid with interval updates` |
| | **400** | `last_review must be a numeric unix timestamp` |
| | **400** | `last_review must be a whole number (unix timestamp)` |
| | **400** | `last_review must be a positive unix timestamp` |
| | **400** | `interval must be a number` |
| | **400** | `interval must be a positive number` |
| | **400** | `hidden must be a boolean` |
| | **400** | `Unsupported operation, supported operations: interval, visibility` |
| | **404** | `Card not found` |
| | **500** | `Error checking card membership`, `Error parsing card data`, `Error updating card` |
| `DELETE /api/decks/{id}/cards/{cardId}` | **404** | `Card not found` |
| | **500** | `Error checking card`, `Error deleting card` |
| `GET /api/decks/{id}/cards` | **404** | `tag not found` (when `tag_id` query is set) |
| | **500** | `Error retrieving cards`, `Error retrieving facts`, `Error retrieving tag` |
| `GET /api/decks/{id}/postpone`, `POST /api/decks/{id}/postpone` | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found` |
| | **500** | `Error retrieving deck`, `Error parsing deck data` |
| `GET /api/decks/{id}/postpone` | **500** | `Error retrieving cards` |
| `POST /api/decks/{id}/postpone` | **400** | `Invalid request payload` |
| | **400** | `steps must be at least 1` / `steps must be at most {max_steps}` |
| | **400** | `latest_review or queue_start is required` / `queue_start is required to skip this many steps` |
| | **400** | `postponed_at must be after latest_review` |
| | **409** | `Deck was reviewed or postponed since the preview` |
| | **500** | `Error postponing reviews` |
| `GET /api/decks/{id}/reviews/by-day` | **400** | `days must be between 1 and 366` |
| `GET /api/decks`, `GET /api/decks/{id}`, `GET /api/decks/{id}/cards`, `GET /api/decks/{id}/reviews/by-day` | **400** | `utc_offset must be between -720 and 840 minutes` |
| | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found` |
| | **500** | `Error retrieving deck`, `Error parsing deck data`, `Error retrieving review stats` |

> **Success (200) with empty study queue:** `GET …/card` may return `"card": []` and `meta.msg` of `No cards in this deck` or `No cards found, please add some facts to your deck`, and with a `mode` also `No cards due` or `No cards left in this mode` — these are **not** errors.

---

### Media

| Endpoint | Status | `msg` |
| -------- | ------ | ----- |
| `POST /api/media` | **400** | `Invalid multipart form`, `Missing or invalid file field`, `deck_id is required`, `invalid client_id` |
| | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found` |
| | **409** | `client_id already in use` |
| | **413** | `File too large` |
| | **415** | `Unsupported media type`, `Invalid JSON document`, or `unsupported media type: {mime}` |
| | **500** | `Media storage not configured`, `Failed to check client_id`, `Failed to verify deck`, `Failed to read file`, `Failed to generate ID`, `Failed to prepare media storage`, `Failed to store file`, `Failed to save metadata` |
| `GET /api/media`, `GET …/meta`, `GET …/{id}`, `DELETE …/{id}` | **400** | `version query parameter v is required when multiple import grants exist for this media` |
| | **403** | `Access denied` |
| | **404** | `Media not found`, `Media file not found` |
| | **500** | `Media storage not configured`, `Failed to list media`, `Failed to load media` |

---

### Quality errors

Also subject to [JWT middleware errors](#cross-cutting-errors). Quality GET/list allow deck owner on source and import; quality DELETE rejects imported decks with **400**; PUT quality requires deck owner (source or import).

| Endpoint | Status | `msg` |
| -------- | ------ | ----- |
| `PUT /api/decks/{id}/facts/{factId}/quality` | **400** | `Invalid request payload` |
| | **400** | `at least one entry is required` |
| | **400** | `entry "{i}": index must be a non-negative integer` (non-canonical keys such as `"02"` included) |
| | **400** | `entry "{i}": index out of range for a fact with {n} entries` |
| | **400** | `entry "{i}": text or audio is required` |
| | **400** | `entry "{i}" text\|audio: score must be between 1 and 10` |
| | **400** | `entry "{i}" text\|audio: model is required` |
| | **400** | `fact not in pinned snapshot` (import deck; fact outside pinned manifest) |
| | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found`, `Fact not found` |
| | **500** | `Error retrieving fact`, `Error parsing fact data`, `Error serializing quality data`, `Error saving quality`, `Error checking fact existence` |
| `GET /api/decks/{id}/facts/{factId}/quality` | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found`, `Fact not found`, `Quality not found` |
| | **500** | `Error retrieving quality`, `Error parsing quality data`, `Error checking fact existence` |
| `DELETE /api/decks/{id}/facts/{factId}/quality` | **400** | `fact quality is only available on source decks` |
| | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found`, `Fact not found` |
| | **500** | `Error deleting quality`, `Error checking fact existence` |
| `GET /api/decks/{id}/quality` | **400** | `max_score must be between 1 and 10` |
| | **400** | `entry must be a non-negative integer` |
| | **400** | `aspect must be text or audio` |
| | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found` |
| | **500** | `Error retrieving quality` |
| `GET /api/decks/{id}/quality/stats` | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found` |
| | **500** | `Error retrieving quality stats`, `Error saving quality stats` |

Contribution submit/inbox errors: [Deck sharing](#deck-sharing).

---

### Client handling notes

1. **Parse errors:** Read `response.body` as JSON; use the `msg` field for user-visible text. Fall back to HTTP status text if the body is not JSON.
2. **401:** Clear the stored JWT and return to login. The frontend `response_normalize_interceptor` treats **401** specially.
3. **Retry:** Only **500** and transient network failures are reasonable retry candidates; **400**/**403**/**404**/**409** need user or data fixes.
4. **Exact string matching:** Prefer matching on stable substrings (e.g. `contributions are only available on imported decks`) rather than every **500** message, which may include internal detail.
5. **Dynamic `msg` values:** Some errors embed IDs or indices (`fact 2: …`, `try delete fact id: abc123`). Treat the prefix pattern as the error kind.

---

## Response examples reference

| Endpoint                                      | Method      | Response shape                                                                                                                                             |
| --------------------------------------------- | ----------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `/auth/register`                              | POST        | `{ "data": { … }, "meta": { "msg": "..." } }` — see [Create a User](#create-a-user)                                                                        |
| `/auth/login`                                 | POST        | `{ "data": { "token", "expires" }, "meta": { "expires" } }`                                                                                                |
| `/auth/logout`                                | POST        | `{ "data": { "msg": "Logged out successfully" }, "meta": null }`                                                                                           |
| `/auth/forgot-password`                       | POST        | With Resend: `{ "data": { "msg" } }`. Dev without key: `{ "data": { "reset_token" }, "meta": { "expires_in" } }`                                       |
| `/auth/reset-password`                        | POST        | `{ "data": { "msg": "Password reset successfully" }, "meta": null }`                                                                                       |
| `/auth/verify-email`                          | POST        | `{ "data": { "msg": "Email verified successfully" }, "meta": null }`                                                                                       |
| `/auth/resend-verification`                   | POST        | `{ "data": { "msg" }, "meta": null }` (always 200 when email valid shape)                                                                                  |
| `/api/profile`                                | GET         | `{ "data": { user profile }, "meta": { "msg" } }`                                                                                                          |
| `/api/profile`                                | DELETE      | `{ "data": { "msg": "Account deleted successfully", "username", "deleted_decks", "anonymized_published_decks" }, "meta": null }`                           |
| `/api/profile/email`                          | PATCH       | `{ "data": { "username", "email", "email_verified", "pending_email" }, "meta": null }` |
| `/api/profile/display-name`                   | PATCH       | `{ "data": { "username", "display_name" }, "meta": { "msg" } }` |
| `/api/decks`                                  | POST        | `{ "data": { "deck_id" }, "meta": { "msg" } }`                                                                                                             |
| `/api/decks`                                  | GET         | `{ "data": { "decks": [ … ] }, "meta": { "total", "msg" } }`                                                                                               |
| `/api/decks/{id}`                             | GET         | `{ "data": { deck + stats }, "meta": { "msg" } }`                                                                                                          |
| `/api/decks/{id}`                             | PATCH       | `{ "data": { "deck_id" }, "meta": { "msg", "updated_at" } }`                                                                                               |
| `/api/decks/{id}`                             | DELETE      | `{ "data": { "deck_id" }, "meta": { "msg" } }`                                                                                                             |
| `/api/decks/{id}/facts/{op}`                  | POST        | Add facts: body `facts[]` with optional `tags` (names) per item; `{ "data": { "fact_length", "fact_ids" }, "meta": { "msg" } }` (no tags in response) |
| `/api/decks/{id}/card`                        | POST        | Add card from existing fact: `{ "data": { "card_id" }, "meta": { "msg" } }`                                                                                |
| `/api/decks/{id}/facts`                       | GET         | `{ "data": { "facts": [ … ] }, "meta": { "msg", "count", "has_more", "limit", "offset", "sort", "total" } }` — defaults `limit` 50, `offset` 0, `sort` `id` |
| `/api/decks/{id}/facts/{factId}`              | GET         | `{ "data": { "fact": { …, "tags": [ … ] } }, "meta": { "msg" } }`                                                                                          |
| `/api/decks/{id}/facts/{factId}`              | PATCH       | `{ "data": { "fact_id" }, "meta": { "msg" } }`                                                                                                             |
| `/api/decks/{id}/facts/{factId}`              | DELETE      | `{ "data": { "fact_id" }, "meta": { "msg" } }`                                                                                                             |
| `/api/decks/{id}/facts/{factId}/quality`      | PUT         | `{ "data": { "quality": { "fact_id", "entries", "updated_at" } }, "meta": { "msg": "Quality updated successfully" } }` |
| `/api/decks/{id}/facts/{factId}/quality`      | GET         | same `data.quality`; `meta.msg` `Quality retrieved successfully`; **404** `Quality not found` if none stored |
| `/api/decks/{id}/facts/{factId}/quality`      | DELETE      | `{ "data": { "fact_id" }, "meta": { "msg": "Quality deleted successfully" } }` — 200 even when nothing was stored |
| `/api/decks/{id}/quality`                     | GET         | `{ "data": { "items": [ { "fact_id", "entries", "updated_at" } ] }, "meta": { "msg": "ok", "effective_score"?, "total_entries", "has_more", "limit", "offset" } }` — no `count`/`total`; defaults `limit` 50, `offset` 0 |
| `/api/decks/{id}/quality/stats`               | GET         | `{ "data": { "verified_aspects", "total_aspects", "verified_facts", "total_facts", "last_fact_id"?, "last_fact_updated_at"?, "cursors"? }, "meta": { "msg": "ok" } }` — see [Quality stats](#quality-stats) |
| `/api/decks/{id}/card`                        | GET         | Optional query `tag_id`, `mode`. `{ "data": { "card": { id, fact_id, template, …, front[], back[] }, "urgency", "next_card"? }, "meta": { "msg", "more"?, … } }` — `next_card` is the second card in the order of the `mode` when present, without a `mode` the second-most urgent (includes its own `urgency`); `more` see [Study modes](#study-modes) |
| `/api/decks/{id}/card`                        | PATCH       | Interval: `{ "data": { "last_review", "due_date", "new_interval" }, "meta": { "msg" } }`; visibility: `{ "data": { "hidden_status" }, "meta": { "msg" } }` |
| `/api/decks/{id}/cards`                       | GET         | Optional query `tag_id`, `stats_only`. `{ "data": { "stats", "cards"? }, "meta": { "msg" } }` — `stats` same shape as GET /api/decks/{id}; `cards` omitted when `stats_only=true` |
| `/api/decks/{id}/reviews/by-day`              | GET         | Optional query `days` (default 7, max 366). `{ "data": { "days": [ { "day", "count" } ], "timezone": "UTC" }, "meta": { "msg": "ok" } }` — see [Reviews by day](#reviews-by-day) |
| `/api/decks/{id}/cards/{cardId}`              | DELETE      | `{ "data": { "card_id" }, "meta": { "msg" } }`                                                                                                             |
| `/api/decks/{id}/postpone`                    | GET, POST   | `GET`: `{ "data": { "latest_review", "queue_start", "step_hours", "break_steps", "max_steps", "options" }, "meta": { "msg": "ok" } }`; `POST`: `{ "data": { "steps", "now" }, "meta": { "msg" } }` — see [Postpone reviews](#postpone-reviews) |
| `/api/decks/catalog`                          | GET         | `{ "data": { "decks": [ … ] }, "meta": { "msg", "count", "total", "limit", "offset", "has_more" } }` — defaults `limit` 50, `offset` 0; optional `query` |
| `/api/decks/catalog/{id}`                     | GET         | `{ "data": { "id", "name", "description", "owner", "fields", "published_version", "fact_count", "card_count", "deck_tag_names", "published_at", "qa_verified", "import_count", "importer_count" }, "meta": { "msg" } }` — one catalog row; **404** if not importable |
| `/api/decks/import`                           | POST        | **201** — `{ "data": { "id", "source_deck_id", "source_version", "imported_at" }, "meta": { "msg" } }`                                                    |
| `/api/decks/{id}/publish`                     | POST        | `{ "data": { "published_version", "visibility" }, "meta": { "msg": "published" } }`                                                                      |
| `/api/decks/{id}/publish-preview`             | GET         | `{ "data": { "published_version", "has_unpublished_changes", "facts", "media", "tags", … }, "meta": { "msg": "ok" } }` — optional `?detail=1` |
| `/api/decks/{id}/updates`                     | GET         | `{ "data": { "source_version", "latest_version", "added_facts", "removed_facts", "edited_facts", "media_changes", "card_template_changes", … }, "meta": { "msg" } }` — see [Get import updates](#get-import-updates-diff) |
| `/api/decks/{id}/sync`                        | POST        | Body optional `target_version`, `decisions[]`; `{ "data": { "source_version" }, "meta": { "msg": "synced" } }` |
| `/api/decks/{id}/contributions/facts/…` etc.  | POST        | **201** — `{ "data": { "contribution_id", "source_deck_id", "type", "status", … }, "meta": { "msg": "contribution submitted" } }` — see [Import overlays & contributions](#import-overlays--contributions) |
| `/api/decks/{id}/contributions`               | GET         | Author inbox: `{ "data": { "contributions": [ … ] }, "meta": { "msg", "count", "total", "limit", "offset", "has_more" } }` |
| `/api/decks/{id}/contributions/{cid}/accept`  | POST        | `{ "data": { contribution + "working_copy_updated", … }, "meta": { "msg": "contribution accepted" } }` |
| `/api/decks/{id}/contributions/{cid}`         | PATCH       | `{ "data": { contribution }, "meta": { "msg": "contribution updated" } }` |
| `/api/decks/{id}/contributions/{cid}/media/{aid}` | GET     | Binary media bytes (not JSON) |
| `/api/tags`                                   | POST        | `{ "data": { "tag": { id, name, description } }, "meta": { "msg" } }` — **201**                                                                            |
| `/api/tags`                                   | GET         | `{ "data": { "tags": [ { id, name, description, deck_count, fact_count, used_on } ] }, "meta": { "msg" } }` — optional `used_on=deck` (+ unused), `used_on=deck&deck_id` (on deck only), `used_on=fact&deck_id` (+ optional `unused=exclude`/`only`); `used_on=fact` alone → **400** |
| `/api/tags/{tagId}`                           | GET         | `{ "data": { "tag": { … } }, "meta": { "msg" } }`                                                                                                          |
| `/api/tags/{tagId}`                           | PATCH       | `{ "data": { "tag": { … } }, "meta": { "msg" } }`                                                                                                          |
| `/api/tags/{tagId}`                           | DELETE      | `{ "data": { "decks_untagged" }, "meta": { "msg" } }`                                                                                                      |
| `/api/tags/{tagId}/facts`                     | GET         | `{ "data": { "facts": [ { "deck_id", "fact_id" }, … ] }, "meta": { "msg" } }`                                                                              |
| `/api/decks/{id}/tags/{tagId}`                | PUT, DELETE | `{ "data": { "tags": [ … ] }, "meta": { "msg" } }`                                                                                                         |
| `/api/decks/{id}/tags`                        | GET         | `{ "data": { "tags": [ … ] }, "meta": { "msg" } }`                                                                                                         |
| `/api/decks/{id}/facts/{factId}/tags/{tagId}` | PUT, DELETE | `{ "data": { "tags": [ … ] }, "meta": { "msg" } }`                                                                                                         |
| `/api/decks/{id}/facts/{factId}/tags`         | GET         | `{ "data": { "tags": [ … ] }, "meta": { "msg" } }`                                                                                                         |
| `/api/media`                                  | POST        | `{ "data": { id, owner, filename, mime, size, checksum, created_at }, "meta": { "msg" } }`                                                                 |
| `/api/media`                                  | GET         | `{ "data": [ media, … ], "meta": { "count", "has_more" } }`                                                                                         |
| `/api/media/{id}/meta`                        | GET         | `{ "data": { id, owner, filename, mime, size, checksum, created_at }, "meta": { "msg" } }`                                                                 |
| `/api/media/{id}`                             | GET         | Download media (binary)                                                                                                                                    |
| `/api/media/{id}`                             | DELETE      | `{ "data": { "msg": "media deleted" } }`                                                                                                                   |

Full JSON examples for each are in the sections above.

---

## Next Steps

- Share decks with **[Deck sharing](#deck-sharing-overview)** (publish → import → overlays / contributions → review updates → sync)
- Organize content with **[Tags](#4-tags)** (deck- and fact-level associations)
- Keep reviewing cards by repeating the **Get Next Urgent Card** and **Review a Card** steps in [Cards](#5-cards)
- **Offline sync** — sync data when back online (planned)
- **Local storage** — cache decks and cards for offline use (planned)
