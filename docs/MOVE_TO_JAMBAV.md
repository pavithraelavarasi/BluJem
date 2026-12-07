# Moving BluJem to the Jambav org

BluJem runs today in the personal **Pavithra** Catalyst org. It should live in the company **Jambav** org. This plan moves everything over without players losing their account, scores, streaks or history, and without the admin losing any puzzle.

Every step that copies data, changes the live app or switches something off is done only after an OK in chat.

## From and to

|                | Today (old)                                     | After the move (new)                            |
|----------------|-------------------------------------------------|-------------------------------------------------|
| Org            | Pavithra, `60093843442`                         | Jambav, `60058535742`                           |
| Project        | BluJem, `90527000000019027`                     | BluJem, `24770000003716271` (already exists, made 3 Dec 2026) |
| Server address | `blujem-60093843442.development.catalystserverless.in` | `blujem-60058535742.development.catalystserverless.in` |
| Environment    | Development only (this is the live one)         | Development only, to start                      |

## What has to move

Checked on 5 Dec 2026.

| Part | What it is | How it moves |
|---|---|---|
| **Data Store tables** | `Users` (91 rows), `Puzzles` (75), `PuzzleCompletions` (445), `PuzzleScores`, `UserScores` | Create the same tables and columns, then copy the rows (see the warning about row IDs below). |
| **Stratus buckets** | `blujem` (cartoons, wordless cartoons, Android update files), `blujem-sources` | Create both buckets and copy every object with the same key. |
| **Functions** | `jumble_auth`, `jumble_data`, `jumble_ai`, `jumble_layout`, `blujem_daily`, `blujem_daily_job` | Deploy the same code from this repo to the new project. |
| **Secret keys** | Sign-in token key, notification key, cron key, GPT upload key, Zia agent keys, and so on | Set them on each new function. Kept in the gitignored `catalyst-config.json` files, never printed. The **sign-in token key must stay the same**. |
| **Job pools** | `NotifyPool` (webhook), `LayoutPool` (function, 256 MB) | Create the same pools. |
| **Cron** | `puzzle_notify_js`, which sends puzzle notifications at 6 AM (Sunday), 9 AM, 3 PM and 9 PM India time | Create it again, pointing at the new server address. |
| **Cache** | The `Default` segment (layout and daily cache) | Use the new project's Default segment and update `LAYOUT_CACHE_SEGMENT_ID` / `DAILY_CACHE_SEGMENT_ID`. The cache rebuilds by itself, so there is nothing to copy. |
| **Authentication** | Hosted Zoho sign-in, used by the admin page | Turn it on in the new project and add the admin as a user. |
| **Slate** | The `blujem-tech` tech-stack page | Deploy it to the new project. Optional, and can wait. |
| **App settings** | The server address in `lib/data/api_client.dart`, plus the Catalyst mobile settings files `AppConfigurationDevelopment.plist` (iPhone) and `app_configuration_development.properties` (Android) | New values from the new project's console (register the Android and iPhone apps there). The settings files stay out of git. |
| **BluJem GPT** | The GPT sends drafts to the server address | Change the GPT action's server address to the new one. |

## Warning: player IDs are row IDs

A player's ID is their row ID in `Users` (`ROWID`). The sign-in token carries it, and scores and completions store it as `UserId`. Catalyst gives **new** row IDs when rows are copied into another project, so a plain copy would:

- break every score's link to its player, and
- make every saved sign-in point to an ID that no longer exists, so every player would have to log in again.

How we avoid that:

1. Copy `Users` first. Store each player's old row ID in a new `OldId` column.
2. Rewrite `UserId` in `PuzzleCompletions`, `PuzzleScores` and `UserScores` from the old ID to the new one, using that mapping.
3. Add a small piece to sign-in so a token with an old ID is looked up by `OldId` and silently swapped for a fresh token with the new ID. Players stay logged in and notice nothing.
4. Check the counts: every table has the same number of rows as the old one, and no score points to a missing player.

Puzzles are found by `PuzzleId`, not row ID, so they copy as they are.

## The steps

### Phase 1: build the new home (players notice nothing)

1. **Set up the new project:** tables and columns, both buckets, job pools, Default cache segment, hosted authentication, and the admin as a user.
2. **Deploy all six functions** to the new project, with the same secret keys. The sign-in token key must stay the same.
3. **Add the old-ID sign-in swap** (step 3 above) to `jumble_auth`, with tests.
4. **First copy of the data:** all Stratus objects, then `Users` with `OldId`, then the other tables with `UserId` rewritten.
5. **Check the copy:**
   - Row counts match.
   - Pictures open.
   - Signing in with an old token works.
   - The admin page opens on the new address.
   - A test puzzle plays on a test account (never a real player's account).
6. **Create the cron** on the new address, but **paused**. The old cron keeps sending notifications until the switch.

### Phase 2: the switch (about 30 minutes, at a quiet time)

Choose a time with no puzzle release close by and no admin uploading, for example around 11 AM or 5 PM India time.

7. **Final copy:** copy again everything that changed since step 4 (new players, scores, puzzles, pictures).
8. **Make the old server forward to the new one:** each old function sends every request on to the same function at the new address and returns its answer. Apps still on the old version keep working, and every new score lands in the new org.
9. **Old admin page:** redirect it to the new admin page.
10. **Notifications:** pause the old cron and start the new one.
11. **BluJem GPT:** change its action to the new address.

### Phase 3: the new app version

12. **Release BluJem 1.40.0** (Android and iPhone), pointing at the new server, together with the new celebrations. Suggested update note, for players only:
    > *BluJem 1.40 is here! Bouncier celebrations when you crack a puzzle, and a faster, more reliable server. Your scores and streak come with you.*
13. **Tell players:**

    | When | How | Text |
    |---|---|---|
    | Release day | The "BluJem 1.40 is here" pop-up (Android) and a TestFlight update (iPhone) | The update note above |
    | Release day | Push notification to everyone | "A new BluJem is ready. Update to keep your streak going!" |
    | After 3–4 days | Push notification, and a banner on Home for anyone still on an old version | "Please update BluJem to keep playing. Your scores are safe." |
    | After 2–3 weeks | The "must update" screen on old versions | "Update BluJem to keep playing." |

    The banner and the "must update" screen are new and have to be built; the pop-up, TestFlight and push notifications exist already.

### Phase 4: tidy up

14. **Watch the old server's forwarding logs.** When almost no old versions are calling it, turn on "must update".
15. **Retire the old project:** keep it, switched off, for a month as a backup. Delete it only after an explicit OK.
16. **Update** the tech-stack page, `docs/UPLOADING.md` and the app memory notes with the new address.

## What could go wrong, and the way back

| Risk | Guard |
|---|---|
| A score or upload lands in the old org after the final copy | The old server forwards everything to the new one from step 8, so nothing more is written to the old org. |
| Players logged out | The sign-in token key stays the same, plus the old-ID swap, both tested in step 5 before the switch. |
| Notifications missed or sent twice | Only one cron runs at a time: the old one is paused in the same step the new one starts. |
| Something is wrong after the switch | Turn off forwarding on the old server. It still has all the data up to the final copy, so the apps work again at once while we fix the new one. |
| The Jambav org has different free-tier limits | Check its plan before Phase 2. |

## Progress

**Phase 1, done on 5 Dec 2026:**
- Tables created, with the same columns. Users also has `OldId` and `JoinedAt`.
- Buckets created: `blujem-jambav` and `blujem-jambav-sources`. The name `blujem` is taken.
- Job pools `NotifyPool` and `LayoutPool` created.
- Hosted sign-in turned on.
- All six functions deployed with `tools/deploy_jambav.sh`. The new-project settings are in `catalyst/jambav/overrides.json`.
- Old-ID translation added (`lib/old-ids.js`). It is on only in the new project.
- First copy done, server to server (`jumble_data/lib/migrate.js`, locked by `MIGRATE_KEY`):

  | Table | Rows |
  |---|---|
  | Users | 91 |
  | Puzzles | 75 |
  | PuzzleCompletions | 447 |
  | PuzzleScores | 591 |
  | UserScores | 38 |

  - Every count matches the old project, and no score is left without its player.
  - 243 files (804 MB) copied. The 12 old Android `.apk` files were left behind on purpose.
  - 5 profile files were renamed to the new player IDs.
- Checked with a read-only test pass (no real account): the same 64 puzzles, the same cartoon bytes and the same leaderboard top 5 on both servers.


**Phase 2, done on 5 Dec 2026 at 22:21 IST:**
- Final copy done (22:16–22:20). Nothing had changed since the first copy.
- The old project's `jumble_auth`, `jumble_data`, `jumble_ai` and `blujem_daily` now forward every request to the new project (`lib/forward.js`, with `FORWARD_TO` set only in the old project's gitignored configs).
  - **Google/Zoho sign-in** is still checked by the old project. It then asks the new project for that player's session over the `FORWARD_KEY` link (`zoho-trusted`).
  - **Proof:** the new project's access logs show requests to the old address arriving from the old server.
- A catch-up copy after the switch found nothing new.
- The copy is now **off** (`MIGRATE_FROM=off`). The old project gets no new data, so copying again would overwrite newer data. **Never run it again.**
- **Notifications:** the old cron keeps calling the old address, which forwards to the new one, so notifications now come from the new data. No new cron is needed until the old project is retired.
- **Catalyst behaviour:** a deploy keeps settings that are simply left out, so to turn a setting off, set it to "off".

**Next, Phase 3:**
- Finish the console steps: public sign-up with Google and Zoho login, and the mobile settings files.
- Point the app at `blujem-60058535742`.
- Release 1.40.0. `tools/publish_update.sh` must upload to the new project.

**Phase 3, prepared on 7 Dec 2026 (not yet published):**
- The Super Admin registered the two apps (`com.dailyjumble.app` / `dailyjumble`, `com.bluejem.app` / `bluejem`). The two settings files were downloaded and installed in the app (git-ignored). The old ones are backed up outside the repo.
- The app now talks to `blujem-60058535742` (`lib/data/api_client.dart`). The version is **1.40.0+41**. `tools/publish_update.sh` now publishes to the Jambav address.
- Checked on the emulator with a login saved before the move: Home, stats and the leaderboard load from the new server, and an old saved login carries over. 199 app tests pass.
- Weekend games played on old versions were saved in the new project through the forwarding.

**To release:** the admin runs `NO_BUMP=1 tools/publish_update.sh "BluJem 1.40 is here! Bouncier celebrations when you crack a puzzle, and a faster, more reliable server. Your scores and streak come with you."`. For iPhone: 1.40.0 (build 44) was archived and uploaded to App Store Connect on 7 Dec 2026 at 10:43 IST (`flutter build ipa` then `xcodebuild -exportArchive` with `destination: upload`). It then processes in TestFlight.

**Left over from Phase 1:**
- **Console (the admin):** in the new project's Authentication, turn on public sign-up and add Google and Zoho social login, as in the old project. Then register the Android and iPhone apps to get the new mobile settings files.
- **Notifications cron:** create it paused, pointing at the new address. The URL carries the cron key, so it is set up in the console, not typed in chat.
- **Final copy at the switch:** run the same copy again. It updates rows that already exist instead of adding them twice.

## Not affected

- Share links and QR codes point to the stores and TestFlight, not to the server.
- Push notifications go through Firebase, which doesn't depend on the Catalyst org. Phone tokens are copied with the data.
- Zia agents keep the same keys.
