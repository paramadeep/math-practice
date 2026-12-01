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
    templates/            question families: facts, fractions, integers (+ registry)
    curriculum.dart       load and validate the syllabus files
    mastery.dart          evidence per level -> level, peak, confidence
    path.dart             gaps, priority, reviews, recommendations
    session.dart          session kinds and the level ratchet
  data/                   Drift tables (db.dart) and the repository
  app/                    app shell, router, theme, Riverpod providers
  features/               home, map, skill, session, game, profile screens
  ui/                     maths text, level bar, keypad, labels
  platform/               save a backup file (Web download / share sheet)
assets/curriculum/        boards/*.json (imported), skills.json (hand-written)
tool/import_kal_index.dart  refresh chapter lists from ../kal-imbamaai
test/                     domain, data and widget tests
web/sqlite3.wasm, web/drift_worker.js   database for the Web (from drift 2.35.4)
```

---

## 3. Everyday tasks

| Task | Command |
|---|---|
| Run in Chrome | `flutter run -d chrome` |
| All tests | `flutter test` (110 tests, about 5 s) |
| Random-generator test on the Web | `flutter test --platform chrome test/domain/rng_test.dart` |
| Lint | `flutter analyze` |
| Web release | `flutter build web --release` → `build/web` |
| Android | `flutter build apk` (debug build works; a release build needs a signing key) |
| After changing `lib/data/db.dart` | `dart run build_runner build` (Flutter's dart) |
| Refresh chapter lists | `dart run tool/import_kal_index.dart ../kal-imbamaai` |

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
| Path | Basics before dependent skills; terms (taught vs get ahead); boards kept apart; reviews; prerequisite gaps |
| Session | Start levels, ratchet, same seed gives the same questions, timed end |
| Data | Learner, attempts, quick-game best, backup restore (restoring twice adds nothing) |
| App | First start shows the welcome form |
| Manual (Chrome, 2026-12-01) | Onboarding (Samacheer and NIOS), practice with typed answers and feedback, summary, map, skill screen, 60-second game (ends on time, "Go again"), backup download, reload on a practice link |

---

## 5. Status

| Step | State |
|---|---|
| S0 Rebuild the plan | Done (this file, DESIGN.md) |
| S1 Content for the slice | Done for Samacheer G6 T3 Fractions (7 skills) and Integers (6), NIOS Level C Integers (5), number facts (4). Written from the textbook text. **Not yet teacher-reviewed** |
| S2 Engine, mastery, tests | Done |
| S3 Map, Path, game, Android + Web | Done. Web built and checked in Chrome; Android debug APK builds (not yet run on a phone) |
| S4 Pilot | Not started |
| S5+ Widen | Not started |

Syllabus source: kal-imbamaai has grades 6-8 maths final in `corpus/md` (2026-12-01).
Grades 9-10 are in progress there. NIOS Secondary (211) and Senior Secondary (311) are
waiting on that project's owner. The markdown garbles formulas (symbol fonts), so read
the PDF page when a formula matters.

---

## 6. Next, in order

1. **Teacher review** of the 22 skills: targets, the meaning of each level, and sample
   questions (use the speed drill and practice screens).
2. **Phone check** of the Android build, then a small **pilot**: about 10 students for 3-4
   weeks in Term III (January), when Grade 6 learns fractions. Collect the backup files
   to see use and compare the map with the teacher's view.
3. **More chapters**: Grade 6 Term III Perimeter and Area, then Grade 6 Terms I-II and
   Grade 7, using kal-imbamaai's `corpus/md`. Then NIOS Level C lessons 1 and 3-8.
4. **Daily challenge** (shared seed per grade and date) and the custom game settings.
5. Printables (worksheets from the same templates), then Stage 2 sync.

## 7. Known limits

* Targets and level meanings are our judgment until a teacher reviews them.
* Grade 6 Term III also has Symmetry and Information Processing; they are on the map
  but have no skills yet (no skills for any chapter outside the slice).
* On the Web, the browser can clear stored data. Users should save a backup.
* The speed of an answer is measured on the device; slow devices make "fast" harder.
