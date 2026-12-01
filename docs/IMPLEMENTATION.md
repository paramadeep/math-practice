# MathMe: Implementation

> How it is built, why, what is done, and what comes next.
> Spec: [`DESIGN.md`](DESIGN.md). Vision: [`VISION.md`](VISION.md).
> Rebuilt on 2026-12-01. The first plan and its review are kept in `.git-ignore/archive/`.

---

## 1. Decisions and why

| Decision | Why |
|---|---|
| **Build a thin slice through every layer first** (one chapter set: engine, mastery, map, path, game) | The risk is in the content and the levels, not the drill UI. A slice can be put in front of students and a teacher early |
| **Curriculum is data.** Chapter lists are imported; skills are written by hand | Chapter lists come straight from the textbooks (kal-imbamaai corpus). Skills need judgment |
| **Levels are question types the app can mark** | "Explain" and "prove" cannot be marked offline without AI, so they are not levels |
| **Mastery is evidence per level, recomputed from attempts** | The first formula gave wrong levels and never faded (see the archived review). This one matches the ladder, fades without practice, and is easy to explain |
| **Attempts and sessions are append-only, with uuid ids** | Sync in Stage 2 becomes a union. Mastery is never synced |
| **Prerequisites recommend, never lock** | School moves on whatever the app says. A lock would fight the school |
| **Our own random generator** | Dart's `Random(seed)` stream may change between releases. The same seed must give the same questions everywhere |
| **English only** | The user's decision (2026-12-01). Notation stays language-neutral |
| **Samacheer and NIOS** | Same app, same skills where they overlap (the integer templates serve both boards) |
| **Android + Web first** | Fewer release targets. Web makes shared links work anywhere |
| **Same stack as the kal_mobile app** (Riverpod 3, go_router, Drift) | One set of patterns across the user's projects |
| **A 10-minute workout is the main action** | The family practises an hour a day in short sessions. Each one is planned fresh, so it moves on and does not repeat (2026-12-01) |
| **Home sync through the Mac, no cloud** | The same child uses several devices at home. Append-only rows make the merge a union (2026-12-01) |
| **Whole-number templates come in sizes per grade** (to 999, 9,999, 99,999) | Each grade gets its own ladder; a Grade 3 child never gets a Grade 5 sum |
| **Earlier skills start with a quick check at the target** | A Grade 4 child should not climb Grade 3 skills from L1 to prove them |

---

## 2. Code map

```
lib/
  domain/                 pure Dart, no Flutter: the part that must be right
    rng.dart              Mulberry32 + FNV-1a (matches the JavaScript reference)
    fraction.dart         exact fractions, prompt markup
    question.dart         Question, choices, mistakes, number forms
    answer_check.dart     parse typed answers; check form; tag the mistake
    errors.dart           one tip per mistake kind
    templates/            question families: facts, fractions, integers, whole numbers (+ registry)
    curriculum.dart       load and validate the syllabus files
    mastery.dart          evidence per level -> level, peak, confidence
    path.dart             gaps, priority, reviews, recommendations
    session.dart          session kinds, workout parts, the level ratchet, no repeats
    workout.dart          plans the 10-minute workout from the Path
  data/                   Drift tables (db.dart), the repository, home sync (sync.dart)
  app/                    app shell, router, theme, Riverpod providers
  features/               home, map, skill, session, game, profile screens
  ui/                     maths text, level bar, keypad, labels
  platform/               save a backup file (Web download / share sheet)
assets/curriculum/        boards/*.json (imported), skills.json (hand-written)
tool/import_kal_index.dart  refresh chapter lists from ../kal-imbamaai
tool/serve_web.py         the home portal: serves build/web, keeps the shared progress copy
tool/serve_web_test.py    its tests
tool/site_data.dart       writes docs/data.js for the project page
docs/index.html           the project page (GitHub Pages, from /docs): interactive explainer
Makefile                  build, test and portal commands (`make` lists them)
test/                     domain, data and widget tests
web/sqlite3.wasm, web/drift_worker.js   database for the Web (from drift 2.35.4)
```

---

## 3. Everyday tasks

`make` lists the commands. The main ones:

| Task | Command |
|---|---|
| Run in Chrome | `flutter run -d chrome` |
| All tests | `make test` (225 app tests in about 5 s, then 9 portal tests) |
| Lint | `make analyze` |
| Build the web app | `make build` (CanvasKit served locally, not from Google's CDN) |
| Ship it to the home devices | `make deploy` (build, restart the portal; devices get it on reload) |
| Portal | `make status` (running? which address?), `make install` / `uninstall`, `start` / `stop` / `restart`, `logs` |
| After changing `lib/data/db.dart` | `make gen` |
| Refresh chapter lists | `make kal` (Samacheer Grades 1-10; NIOS Levels A, B, C) |
| Refresh the project page data | `make site` (after changing skills, templates or practice rules) |
| Random-generator test on the Web | `flutter test --platform chrome test/domain/rng_test.dart` |
| Android | `flutter build apk` (debug build works; a release build needs a signing key) |

The portal starts when the user logs in; with FileVault on, that is at machine start.
Test against a second portal, never the live one:
`/usr/bin/python3 tool/serve_web.py --port 8799 --data .git-ignore/test-home.sqlite`.

**Add a skill:** add it to `skills.json` under its chapter id. Write it from the
textbook section and exercises, and fill `section` and `ref`. Run `flutter test`. The
curriculum test checks ids, templates, levels and prerequisites.

**Add a question family:** write a `Template` in `lib/domain/templates/` and register it
in `registry.dart`. The template test then runs 300 seeds on every level, typed and
multiple choice. It checks that:
* the right answer, typed in the asked form, is accepted;
* choices are unique;
* no modelled mistake equals the right answer;
* every prompt written as an expression works out to the stored answer;
* each level produces at least 8 different questions.

---

## 4. Testing

| Area | Tests |
|---|---|
| Random generator | Matches the JavaScript reference values, on the VM and in Chrome |
| Templates | The property checks above, for 21 families × every level |
| Answer checking | Parsing; simplest, mixed and improper forms; mistake tagging |
| Mastery | Cases from the plan review; fading; lucky answers; one bad session; 60 simulated students |
| Path | Basics before dependent skills; terms (taught vs get ahead); boards kept apart; reviews; prerequisite gaps; number facts by grade (Grade 1, Grade 3, NIOS Level B) |
| Session | Start levels, ratchet, same seed gives the same questions, timed end |
| Workout | Parts and 10 minutes; facts as warm-up, chapter skills as practice; quick-check starts; back-to-back workouts differ; reviews; no repeats in a session; recent questions avoided |
| Home sync | Two in-memory devices against a fake portal: both ways, ended sessions, newest profile edit, reset store, paging, bad rows |
| Portal (Python) | `make test-server`: merge rules, paging, reset, bad rows, HTTP ping, sync and files |
| Data | Learner, attempts, quick-game best, backup restore (restoring twice adds nothing) |
| App | First start shows the welcome form |
| Manual (Chrome, 2026-12-01) | Onboarding (Samacheer and NIOS), practice with typed answers and feedback, summary, map, skill screen, 60-second game (ends on time, "Go again"), backup download, reload on a practice link |
| Manual (home portal, 2026-12-01) | Headless Chrome on the LAN address (plain http, not a secure context): learner kept after reload; Today, map and game right for Grade 1 and Grade 4; a workout from warm-up into typed practice; a second browser profile picks the synced learner and adds a new one; no console errors |

---

## 5. Status

| Step | State |
|---|---|
| S0 Rebuild the plan | Done (this file, DESIGN.md) |
| S1 Content | 47 skills: number facts (4, with start grades); Samacheer Grades 3-5 Numbers and fractions (25); G6 T3 Fractions (7) and Integers (6); NIOS Level C Integers (5). Written from the textbook text. **Not yet teacher-reviewed**. Chapter lists: Samacheer Grades 1-10, NIOS Levels A-C |
| S2 Engine, mastery, tests | Done |
| S3 Map, Path, game, Android + Web | Done. Web built and checked in Chrome; Android debug APK builds (not yet run on a phone) |
| S3b Daily workout, home portal and sync | Done (2026-12-01). In use at home |
| S4 Pilot | Not started |
| S5+ Widen | Not started |

Syllabus source (kal-imbamaai, 2026-12-01): chapter indexes for Samacheer Grades 1-10
and NIOS Levels A-C are final. The section markdown was re-cut on 2026-12-01; a pass that
fixes formulas in the maths text is still to come, so read the PDF page when a formula
matters. kal-imbamaai also has NIOS Secondary (211, Class 10) and Senior Secondary
(311, Class 12) maths; they are not imported (not part of Open Basic Education).

---

## 6. Next, in order

1. **Teacher review** of the 47 skills: targets, the meaning of each level, and sample
   questions (use the speed drill and practice screens). Print samples with a small
   script over `allTemplates` (one is in `.git-ignore/sample_questions.dart`).
2. **Phone check** of the Android build, then a small **pilot**: about 10 students for 3-4
   weeks in Term III (January), when Grade 6 learns fractions. Collect the backup files
   to see use and compare the map with the teacher's view.
3. **More chapters**: Grade 6 Term III Perimeter and Area, then Grade 6 Terms I-II and
   Grade 7, using kal-imbamaai's `corpus/md`. Then NIOS Level C lessons 1 and 3-8.
   Next for Grades 3-5: money and measures (they need decimal answers on the keypad),
   time and the calendar. Grades 1-2 need counting and number names. NIOS Levels A-B can
   reuse the Grade 3-5 templates (their chapters match).
4. **Daily challenge** (shared seed per grade and date) and the custom game settings.
5. Printables (worksheets from the same templates), then Stage 2 sync.

## 7. Known limits

* Targets and level meanings are our judgment until a teacher reviews them.
* Grade 6 Term III also has Symmetry and Information Processing; they are on the map
  but have no skills yet (no skills for any chapter outside the slice).
* On the Web, the browser can clear stored data. Users should save a backup.
* Home sync covers the Web app opened from the portal. The Android app does not sync yet.
* No password on the portal: anyone on the home Wi-Fi can open it.
* The Mac's IP address can change after a restart. Use `http://<Mac name>.local:8765`
  (iPhone, iPad, Mac), or reserve the Mac's address in the router.
* The speed of an answer is measured on the device; slow devices make "fast" harder.
