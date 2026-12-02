# untitled

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Lab: Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Cookbook: Useful Flutter samples](https://docs.flutter.dev/cookbook)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.

## Permanent challenge frames — 19 November 2026

Open **Profile → Challenges** for the new reward collection. `lib/pages/challenge_rewards_page.dart` displays server progress and applies unlocked frames; `lib/challenge_rewards.dart` parses the cached snapshot. `lib/widgets/reward_avatar_frame.dart` displays the transparent 5×3 sprite sheet in `lib/assets/rewards/avatar_frames_v1.png`. Stable IDs and sprite slots are registered in `lib/widgets/challenge_rank_visuals.dart`.

The approved rank identities use the existing milestones: Beginner/عليمي 5 (bronze), Good/زين 10 (silver), Professional/محترف 15 (gold), Legendary/أسطوري 20 (diamond), Best/أحسن واحد 30 (crown). Each tier has a permanent frame and banner; the earlier reward_rank_* IDs remain owned and render their original artwork. Game challenges require 10 combined card-game wins, 5 wins each for backgammon/chess/football/racket games/basketball/billiards/bowling, and 50 total wins for the moon frame. Wins are lifetime recorded results, including existing matches. Losses and manual scorekeeper rounds do not count as wins.

The API owns eligibility and permanent `UserItem` entitlements. No seasonal reset deletes rewards or changes the selected frame. `AppState` caches ownership across restarts and offline refresh failures; switching accounts clears that cache, and equipping requires server acceptance. A fresh device recovers rewards from the server. The original theme challenges remain available separately.

Deploy the matching API changes before shipping this app. No schema migration or reset is needed; locked/inactive reward items cannot be bought. The old app continues to work, but the new frame artwork requires the new client. This feature does not auto-equip a prize, charge pearls, or change leaderboard rules.

Tests: `flutter test test/challenge_rewards_test.dart test/profile_dashboard_test.dart`, `flutter analyze`. See API `src/store/challenge-rewards.ts` for rules; keep IDs/slots synchronized when adding new art.


### Heritage collection

Twelve additional permanent win rewards use `heritage_frames_v1.png` (4×3 cells). Stable slots 15–26 follow the classic 0–14 slots, so existing frames and cached choices keep their artwork. The Challenges page lists these under **تحديات تراثية**. General wins unlock engraved gold (3), dhow (10), Kuwait towers (25), swords (30), and falcon (75). Popular-game wins unlock ghutra (5) and tent (10); sports wins unlock the fort (15); card-game wins unlock coffee (20) and heritage cards (30); backgammon/chess each unlock their heritage frame at 15 wins. All counts are lifetime server-recorded wins. No new migration or reset is required.


### Profile editor and paired rank rewards

`lib/pages/profile_appearance_editor.dart` replaces the old horizontal theme picker with an owned-only grid, photo upload/removal, live draft preview, unlocked rank banners and plain background colors. Saving sends frame/themeId and banner/cardId together to PATCH /users/me; failed saves or dismissed drafts do not change the stored selections. A selected banner paints in both the Profile hero and the shared home header. `lib/widgets/rank_identity.dart` is the single display mapping for the approved names, metals, thresholds, medal painter and scalable banner artwork. `rank_levels_sheet.dart` shows all five tiers with their point thresholds, medal, frame and banner. Current-rank badges use the new medal in place of the controller icon.

Versioned IDs reward_tier_{beginner,good,professional,legend,best} select frame slots 1–5 from the existing art. Matching reward_banner_* items are StoreKind.card; no new schema field is needed. Beginner frame/banner are starter entitlements even before a first match. Higher tiers use server-recorded badge history and unlock in pairs. Old cosmetics stay compatible; legacy rank challenges are hidden from the main rank-reward list but their owned frames remain in the editor. Deploy API before the new client. Tests in test/profile_appearance_test.dart cover the approved mapping, one-request saves, rejected saves, owned-only choices, draft dismissal and responsive editor layout.


## Adaptive phone and foldable layout — 21 November 2026 (included in 10.0.35 / build 43)

The main shell uses a centered content pane up to 960 logical pixels and a compact profile header when available body height is below 620. The normal header leaves measured space for scaled name/ID text; compact mode preserves profile, current rank and notifications without occupying most of a short screen. Current tab/game state is preserved on resize. FoldAwareApp continues to exclude reported hinges and half-open folds; layout is based on constraints rather than handset model names.

`lib/widgets/responsive_catalog_grid.dart` is shared by game, sponsor and dewanyah catalogs and the quick game picker. Column counts depend on actual pane width; tile heights allow scaled text. Primary buttons use a flexible two-line label on both platforms, and Start/Join stack on narrow panes or large text. Board indicators wrap within the pane, and leaderboard height adapts on short screens. GamesPage default-selection notifications are deferred until after the first frame to avoid a parent rebuild during layout.

`test/adaptive_home_test.dart` exercises all five tabs on iOS/Android at 280×600, 320×640, 720×740, 844×390 and 1200×800 with 1.6× text, horizontal/vertical hinge avoidance, and preserving GamesPage state during folding. Golden previews cover unfolded and landscape layouts. These are software geometry checks, not physical-device certification. No backend, match rules or scorekeeping data changed. Deliver via a new mobile build; pushing source alone does not update installed UI. Existing 10.0.33 (41) AAB/IPA artifacts remain unchanged.

### Home layout and recorded game statistics — 22 November 2026 (included in 10.0.35 / build 43)

- `lib/widgets/home_game_controls.dart` contains the native orange/teal room actions and responsive category cards shared by the home and game selection pages. Room creation, QR joining and scope selection still call the existing flows in `leaderboard_hub_page.dart` and `games_page.dart`.
- `lib/main.dart` retains the centered player card, earned frames/banners and badges; the extra logo above the home card is removed at the user’s request; the card is slimmer and still collapses for short panes. The existing game artwork files are unchanged.
- `GET /api/users/:id/stats` now adds `gameStats: { [gameId]: { wins, losses } }`. Counts and existing totals come from one parameterized read of lifetime `MatchParticipant`/`Match` records, with no schema changes or new result/wallet writes. Old clients can ignore the added field.
- `lib/state.dart` caches that snapshot by stable user ID. `ProfilePage._openStatistics` listens for refreshed results, displays wins/losses per game and a win-share bar, and avoids showing missing server detail as a recorded zero. Older responses that omit `gameStats` preserve a valid cache. A new account does not inherit another account's results.
- Deployment: the design and statistics client are included in `10.0.35 (43)`, prepared on 22 November. Publish the accompanying additive API change to enable `gameStats`; no new database migration is required. The previous `10.0.34 (42)` binaries do not include the 22 November design. The owner reported uploading build 43 before requesting source publication on 24 November. Source publication does not upload or submit another store binary.
- Verification: viewport/hinge/text sizing and category navigation in `test/adaptive_home_test.dart`; snapshot persistence/rename/account isolation in `test/server_game_results_test.dart`; live statistics sheet in `test/profile_dashboard_test.dart`; API contract/query binding in `src/users/users.stats.spec.ts` in the API repository. Tests use fixtures and do not alter production matches.

- Scope selection follow-up (22 November): `lib/widgets/game_scope_choices.dart` renders the general/sponsor/dewanyah cards with the supplied transparent `lib/assets/room_scopes/scope_icons.png` sheet. Sprite regions are clipped at render time; the source image is unchanged. There is no logo or upper illustration on this page. Sponsor availability and dewanyah membership checks still use the existing callbacks. The start label is «إنزلي», and the games page places both start/join actions before the categories. `test/game_scope_choices_test.dart` covers the layout, disabled dewanyah selection and action ordering.

- Dashboard follow-up (22 November): `RoomActionCard` sets Arabic RTL explicitly instead of inheriting an English device locale; the join label is «شرّف» in home and games. `DewanyahListPage` uses a compact embedded header, summary cards, horizontal dewanyah cards with existing theme colors/photos, a collapsible leaderboard and a request button with `ScopeChoiceArt(slot: 2)`. Existing join, membership, request validation/location and board loaders are retained. `test/dewanyah_dashboard_test.dart` uses a mock HTTP client, verifies request/board opening, larger text and explicit RTL/LTR action placement.

Publication validation (24 November 2026): the production application and API source matched the prepared build 43 fingerprints before publication. The local rendering check showed small edge-pixel differences (0.04–0.25%) in eight golden images with identical layout; these images were visually reviewed and refreshed, then all 74 Flutter tests passed again with strict comparisons. Only test images/documentation changed after binary preparation. The uploaded AAB/IPA/symbol archive hashes remain unchanged. API build and all 20 tests also passed.

### Public player appearance — 30 November 2026 (10.0.36 / build 44)

`lib/pages/player_profile_page.dart` refreshes the viewed player's public stats by stable account ID, then renders their selected frame, rank banner and native rank medals. Leaderboard/dewanyah navigation passes that ID and preserves complete cached snapshots when rows omit appearance fields. Explicit null removes an old selection; missing/failed responses preserve cached appearance. Responses for a previously viewed account are discarded. Other players never inherit the viewer's pearl or badge progress.

The API repository's `GET /api/users/:id/stats` now includes nullable `frameId` and `cardId` alongside the existing `themeId`. This is an additive response change with no database migration. Publish the API and ship a new mobile build to deliver the fix; an API push alone cannot replace the installed profile UI. Build 43 artifacts are unchanged. Regression coverage is in `test/public_player_appearance_test.dart` (including a visual golden, narrow/large panes, large text, removal, offline cache, namesakes and late responses) and API `src/users/users.stats.spec.ts`.

### Monthly champions, settings and retained rank progress — 1 December 2026 (pending deployment/new release)

- `lib/widgets/monthly_champions.dart` replaces the default live home leaderboard with the last **completed Kuwait month**, older/newer arrows, a visible-game picker, a podium and historical results. Current-month rankings remain accessible separately. It reads `GET /api/leaderboard/monthly?seasonYm=202611&gameId=…`; missing archives stay empty and failures are retryable. Late responses cannot replace another selected month. Profile links use stable account IDs and current owned avatar frames/banners; historical scores remain immutable.
- `lib/pages/account_settings_page.dart` is the single settings destination opened by the top profile button. Redundant dashboard settings/personal-profile links are removed. Personal editing and verified password recovery reuse existing flows; notification controls read real SDK permission/subscription state, biometrics require device authentication, and mute/privacy use existing persisted settings. The supplied `lib/assets/ui/gold_icons.png` remains unchanged and is clipped by `GoldAppIcon`. Terms/policies are intentionally omitted at the owner's request until an official destination exists.
- `AppState.mainGames` now omits empty categories. Public game selection, home quick selection, general rankings and monthly game options use this filtered catalog. Sponsor/dewanyah catalogs and existing rooms retain their separate rules. Hiding a game never deletes history or match results.
- `pearlsForGame` remains the spendable monthly wallet. `displayPearlsForGame` and `gameBadgeProgress` show retained earned rank progress. Example: a saved 17 stays visible while a new month's real wallet starts at 5; reaching 17 grants no extra progress, and 18 advances it. Progress below the first promoted rank (10) resets to 5. Account changes and logout clear retained local rank state; stale snapshots from other accounts are ignored. Fresh server snapshots are stamped to the current Kuwait month so they are not locally reset again.
- The API's additive `rankHighWater` migration is **required before deploying the API**, followed by a new mobile release. Existing prepared `10.0.36 (44)` AAB/IPA/archive files predate these December changes and were not rebuilt or altered. See API README for migration and recovery limitations. No Neon migration, git push or store upload was performed for this change.
- Regression coverage: `test/monthly_champions_test.dart` (month rollover, 17/5 wallet separation, account isolation, hidden categories, stale month replies, public profile links and settings at 280/390/840px with large text), plus the complete existing app suite. Reviewed previews: `test/goldens/home_monthly_champions.png`, `monthly_champions.png`, `account_settings.png` and the changed home/profile goldens. These are fixture previews and geometry tests, not physical-device certification.

### Google/Apple sign-in and phone verification — 1 December 2026 (disabled pending configuration)

Activation instructions and implementation map: [SOCIAL_SIGN_IN_SETUP.md](docs/SOCIAL_SIGN_IN_SETUP.md). Provider buttons remain hidden by default. New social accounts explicitly accept a seven-day phone-verification deadline; legacy accounts linked through an authenticated session are exempt. Verification clears the deadline. The server cleanup worker is independently opt-in and defers deletion while a shared match remains unsettled.

Validation: Flutter analysis clean and all 97 Flutter tests passed; API build and all 55 API tests passed. Android debug and unsigned iOS device debug builds succeeded. An isolated PostgreSQL test verified OTP binding, deadline removal, legacy-account protection, match deferral and expired-account deletion. Real Google/Apple authentication and delivery of SMS still require the owner's provider configuration and acceptance testing. No production migration, push, cleanup activation or new store artifact was performed; saved release 44 predates these changes.

### iOS startup compatibility — 2 December 2026 (pending new store release)

The production entrypoint exited before login on an iOS 27.2 simulator because its scene lifecycle manifest was missing. The native `AppDelegate` now registers plugins and the game notification channel through the implicit engine callback; `Info.plist` declares `FlutterSceneDelegate`. Simulator cold launches succeeded on iOS 27.2 (login) and iOS 26.2 (restored session/home). No database/server/account changes were made and saved build 44 artifacts are unchanged. See [incident evidence and delivery limits](docs/IOS_STARTUP_INCIDENT_20261202.md); the affected user's own iOS version/crash is still needed to establish whether this is their exact cause.

### Android 10.0.37 / build 45 — 2 December 2026

Signed AAB and APK are prepared in `build/releases/10.0.37+45/`, with release notes, checksums and verification reports. The certificate matches build 44. The release APK (not a debug build) rendered login/registration and survived three cold launches and screen rotation on a fresh Android 16/API 36 arm64 emulator, with an empty crash log. Physical-device and real-account login acceptance testing were not performed; Google/Apple buttons remain off. The prior 97 Flutter tests and clean analysis apply to this source; only release version/configuration changed afterward. No database mutation, account signup, SMS or store upload was part of Android preparation. Existing build 44 files remain intact. This delivery does not include a new signed iOS IPA.
