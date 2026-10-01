# Connect your own Instagram and TikTok — the memo

Written 2026-10-01 by the backend session, from the vendors' current docs read that day (links
at the end). Anything not confirmed in a doc is marked **verify**, to be settled by the first
real call in development mode, not guessed at.

**Matthew decides from this page.** Registering the two developer apps takes days and review
takes longer, so the registration can start before any code exists.

---

## 1. The decision in one screen

**What connecting gets you:** your own posts arrive in Quokka as items, get transcribed and broken
down like anyone else's, and the platforms' **real numbers** for them settle the Mind's
`.nextConnectedPost` bets. It does **not** unlock anyone else's videos: both APIs return only the
signed-in account's own posts (`docs/INGEST.md`, `RESEARCH-TRANSCRIPTS.md`).

| | Instagram | TikTok |
|---|---|---|
| Who can connect | **Professional accounts only** (creator or business) | Any account |
| Your own posts | Yes, `GET /me/media` | Public videos only, `POST /v2/video/list/` |
| A downloadable video file | `media_url`, **but omitted when the reel has copyrighted audio** (licensed music) | **None.** Share link and embed only |
| Numbers per post | views, reach, likes, comments, shares, saves, **average watch time, skip rate** | views, likes, comments, shares |
| Works before review | Yes: people with a role on the app (Standard Access) | Yes: sandbox, up to 10 of your own accounts |
| To open to everyone | App Review + **Business Verification** (Advanced Access) | App Review |
| App Privacy answer | **Stays Data Not Collected** if the worker stores nothing (§5) | Same |

**Recommendation:** register both apps now, under HMU, INC. Build connect against **your own
accounts in development mode / sandbox**, which needs no review, and prove the loop end to end:
your posts arrive, they get broken down, and real numbers settle a bet. Submit for review only once
that works and there is a public website with a privacy policy and terms (§6), which both vendors
require. Connect stays `.unavailable` for everyone else until each platform approves the app, and
it is switched on per platform from the worker config with no App Review.

**Four answers I need from you**, at the bottom (§8).

---

## 2. Instagram — "Instagram API with Instagram Login"

- **Accounts:** professional only, "businesses and creators". A personal account cannot connect.
  Switching is free and reversible in Instagram: Settings → Account type and tools → Switch to
  professional account (**verify** the menu path on your phone).
- **Scopes Quokka asks for:** `instagram_business_basic` (profile + media list) and
  `instagram_business_manage_insights` (per-post numbers). Not publish, comments or messages.
  The old `business_*` scope names stopped working on 2025-01-27.
- **Your own reels:** `GET graph.instagram.com/me/media` with fields such as `id`, `media_type`,
  `media_url`, `permalink`, `thumbnail_url`, `timestamp`, `like_count`, `comments_count`. The
  reference lists `caption` and `media_product_type` as Facebook-Login-only: **verify** on the
  first call.
- **The file:** `media_url` is "the URL for the media". The doc says it "is omitted from
  responses if the media contains copyrighted material ... Examples of copyrighted material can
  include audio on Reels." Plenty of reels use licensed music, so **when `media_url` is missing,
  the item goes through rung 2 on its `permalink`**, the same as a reel you saved from someone
  else. When it is present, it goes straight to the speech model with no web view.
- **Numbers (reel insights):** `views`, `reach`, `likes`, `comments`, `shares`, `saved`,
  `total_interactions`, `ig_reels_avg_watch_time`, `ig_reels_video_view_total_time`,
  `reels_skip_rate` (the share of viewers who skipped in the first 3 seconds), `reposts`. Several
  are flagged "in development" or "estimated". Data can be **up to 48 hours late** and is kept for
  **2 years**. `reels_skip_rate` is the closest thing to a hook score any platform gives, which
  makes it the natural metric for settling hook bets.
- **Before review:** Standard Access is "intended for apps that will only be used by people who
  have roles on them, during app development, or for testing your app." You add your own
  Instagram account as a tester, accept the invite, and connect works for you with no review.
- **To open it to everyone:** Advanced Access, which "necessitates App Review and Business
  Verification". Review needs a screencast per permission (English UI), test credentials, a
  privacy policy URL, and at least one successful call per permission before you submit. Business
  Verification is of the company, HMU, INC.
- **Tokens:** the authorization code lasts 1 hour, single use. The code becomes a short-lived
  token (1 hour, needs the app secret), which becomes a **long-lived token (60 days)**. That token
  refreshes itself (`ig_refresh_token`, once it is at least 24 hours old and not expired), and the
  refresh needs **no secret**, so the phone can do it.
- **Redirect:** it must exactly match a registered https URI, so it is the worker (§4), not a
  custom app scheme.

## 3. TikTok — Login Kit + Display API

- **Scopes:** `user.info.basic` (open id, avatar, display name), `user.info.stats` (follower,
  following, likes and video counts), `video.list` ("Read a user's public videos").
- **Your own videos:** `POST open.tiktokapis.com/v2/video/list/`, 20 a page, newest first,
  **public videos only**. Fields: `id`, `create_time`, `share_url`, `title`, `video_description`,
  `duration`, `width`, `height`, `cover_image_url` (expires in 6 hours), `embed_html`,
  `embed_link`, `like_count`, `comment_count`, `share_count`, `view_count`, `is_aigc`.
- **The file:** **there is none.** Your own TikToks go through rung 2 on `share_url`, the path
  already proven for TikTok on the simulator. No watch-time or retention numbers either: TikTok's
  public API stops at counts.
- **Before review:** sandbox mode lets you "try out integrations without having to submit your app
  for review". Up to **10 TikTok accounts you own** can be target users, and up to 5 sandboxes per app.
- **To open it to everyone:** App Review, with a demo video of the whole flow (starting from opening
  the app, up to 5 videos of 50 MB each) and an official website where "Privacy Policy and Terms of
  Service links must be visible ... without having to open a menu". It rejects apps that are
  "still in development or testing" or "for private or personal use". No review time is published.
- **Tokens:** access token **24 hours**, refresh token **365 days**. Refreshing needs the client
  secret, so it goes through the worker. Revoking works the same way.
- **The login itself:** TikTok's iOS route is its SDK (`TikTokOpenAuthSDK`) with a **universal-link**
  redirect and associated domains. That would be a new dependency and an SDK in a Data Not
  Collected app. The other route is **Login Kit for Web** (`tiktok.com/v2/auth/authorize/`, https
  redirect) inside `ASWebAuthenticationSession`, with no SDK. Its docs neither allow nor forbid
  that from a phone: **verify in the sandbox first**. If it fails, the SDK is the fallback, and
  adding it needs your OK.

## 4. Token exchange on the worker — and nothing stored there

The client secrets never ship in the app. The worker holds them and swaps codes for tokens, then
forgets. The posts and numbers themselves come **straight from Meta and TikTok to the phone**
with the person's own token. They never touch the worker.

| Route | Does |
|---|---|
| `GET /connect/{platform}/start?state=…` | 302 to the platform's authorize page with the worker's client id, scopes and redirect |
| `GET /connect/{platform}/callback?code&state` | 302 to `quokka://connect/{platform}?code&state`, which `ASWebAuthenticationSession` catches |
| `POST /connect/{platform}/exchange` `{code}` | Calls the token endpoint with the secret (Instagram: then swaps to the 60-day token). Returns tokens. **Not logged, not stored** |
| `POST /connect/tiktok/refresh` `{refresh_token}` | TikTok only. Instagram refreshes from the phone |
| `POST /connect/tiktok/revoke` `{access_token}` | On disconnect |

- **Phone:** the app makes `state` and checks it on the way back. Tokens live in the Keychain
  (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, not synced). Disconnecting deletes them and
  revokes where the platform allows.
- **Worker:** stateless (no KV, no D1). Client ids are plain vars in `wrangler.toml`. **Secrets are
  set by you** with `wrangler secret put INSTAGRAM_APP_SECRET` / `TIKTOK_CLIENT_SECRET`. Request
  logging must not include bodies or query strings on `/connect/*`.
- **The switch:** `ResolverConfig.connections` (already shipped, `20f6053`) names the platforms
  that are on. It is absent or empty until a platform approves the app, and fails closed to
  `.unavailable`. A config naming a platform this build doesn't know drops that entry, not the
  whole config.

## 5. What changes in App Privacy and the review notes

- **App Privacy can stay "Data Not Collected"**, on one condition. Apple: "if an authentication
  token ... is sent on a server call and not retained, or if data is sent to your servers then
  immediately discarded after servicing the request, you do not need to disclose this." The
  exchange in §4 is exactly that, and the posts and numbers flow platform → phone. **The condition:**
  the worker stores and logs nothing from `/connect/*`, forever. The day it stores a token, the
  answer changes to at least **User ID** (handle / account id), Linked to the user.
- **No SDK** keeps that true. Apple counts data an embedded login SDK collects, which is one more
  reason for TikTok's web login over its SDK (§3).
- **The review notes must change.** `docs/TIMELINE.md` and `docs/ASC-SETUP.md` promise Quokka
  "never signs in to Instagram ... never asks for Instagram credentials". With connect on, the first
  half is false. New wording, ready when connect ships:
  > Quokka can optionally connect the user's **own** Instagram professional account or TikTok
  > account through each platform's official login (OAuth), to show that user's own posts and
  > their own post statistics. Quokka never sees the password, never automates an account, and
  > reads only the signed-in user's own content. Tokens are kept in the device Keychain; Quokka's
  > server exchanges the login code and keeps nothing.
- **Sign in with Apple (4.8)** applies only when a third-party login is the app's *account* login.
  Quokka has no accounts, and connecting is a data link, so it should not apply. **Verify** against
  the guideline text before submission.
- **Privacy policy:** needs a section on connected accounts: what is read, that it stays on the
  phone, how to disconnect, and that the server keeps nothing. Both vendors require the policy URL.

## 6. Your portal steps

**Before either one:** a public website with a privacy policy page and a terms page, both linked
on the home page without a menu (TikTok checks this). The `web/` app (Glass's lane) can host
them. It needs a domain and a deploy, and the policy text is mine to draft.

**Meta / Instagram**
1. developers.facebook.com → My Apps → **Create app**, type **Business** ("If your current Meta app
   type is not a Business type app you will need to create a new app").
2. Add the **Instagram** product → **API setup with Instagram business login**.
3. Business login settings → valid OAuth redirect URI:
   `https://quokka.matthew-parkk0.workers.dev/connect/instagram/callback` (watch for the trailing
   slash the dashboard adds).
4. App roles → add your Instagram account as a **tester**, then accept the invite in Instagram
   (**verify** where Instagram shows it today).
5. Make sure that Instagram account is **professional** (§2).
6. App settings → Basic: privacy policy URL, app icon, category.
7. Paste me the **Instagram App ID** (public). Set the secret yourself:
   `wrangler secret put INSTAGRAM_APP_SECRET` from `backend/worker`.
8. Later, to open it to everyone: Business Verification for HMU, INC., then App Review.

**TikTok**
1. developers.tiktok.com → Manage apps → **Connect an app**, as the organization (HMU, INC.).
2. Add **Login Kit** with scopes `user.info.basic`, `user.info.stats`, `video.list`.
3. Platform **Web**: the website URL, plus redirect URI
   `https://quokka.matthew-parkk0.workers.dev/connect/tiktok/callback`. Add **iOS** too, in case
   the SDK fallback is needed.
4. **Create a sandbox** and add your TikTok account as a target user.
5. Paste me the **client key** (public). Set the secret yourself:
   `wrangler secret put TIKTOK_CLIENT_SECRET`.
6. Later: App Review, with the demo video and the website.

## 7. Build order once you say go

1. Worker `/connect/*` routes plus tests, deployed **only with your OK for that deploy**. Config
   `connections` stays empty in production.
2. In-app flow: `ASWebAuthenticationSession` → exchange → Keychain → `.connected(handle:posts:)`.
   `posts` stays nil until the first fetch, never a made-up 0.
3. Your own posts arrive as items, `origin` "connected" (one migration), through the same
   transcript → breakdown loop. Instagram: `media_url` when present, else rung 2 on the permalink.
   TikTok: rung 2 on `share_url`.
4. Real numbers stored raw per fetch (absent when not given, never `0`) settle `.nextConnectedPost`
   bets against your own median. Instagram's `reels_skip_rate` and average watch time make the
   strongest hook bets.
5. Switch each platform on in the worker config for your accounts only, prove it on your phone,
   then submit for review.

## 8. Answers I need from you

1. **Is your Instagram a professional (creator) account**, or are you OK switching it?
2. **The website for the privacy policy and terms:** which domain, and is the `web/` app the place
   (Glass deploys)?
3. **Register both apps under HMU, INC.** (needed for Meta Business Verification later)?
4. **TikTok web login first, SDK only if web fails** in the sandbox (the SDK is a new dependency)?

---

**Sources, read 2026-10-01:** Meta: Instagram API with Instagram Login overview, Business Login,
Get Started, IG Media reference, Media Insights reference, Platform overview (access levels,
tokens), App Review. TikTok: Display API overview, List Videos, Video Object, Scopes reference,
Sandbox, User access token management (v2), Login Kit for Web, iOS Login Kit quickstart, App Review
guidelines. Apple: App Privacy Details on the App Store.
