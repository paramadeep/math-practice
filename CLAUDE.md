# MathMe

Flutter maths-practice app: syllabus map + adaptive practice + number-facts game.
English only. Boards: Samacheer Kalvi (`tn`) and NIOS (`nios`). Read docs/DESIGN.md
(spec) and docs/IMPLEMENTATION.md (code map, commands, status) before changing things.

## Rules
- `lib/domain/` is pure Dart (no Flutter imports). Keep business logic there, with tests.
- Skill ids never change once shipped (attempts point to them). Add `replacedBy` if a skill is split.
- Mastery is computed from attempts; never store a level as truth. Sessions and attempts are append-only.
- Use `Rng` (lib/domain/rng.dart), never `dart:math` `Random(seed)`, for anything that must repeat.
- Every level of a skill must be a question type the app can mark. No "explain/prove" levels.
- Prerequisites recommend, never lock.
- New template: register it in `templates/registry.dart`; `test/domain/templates_test.dart` must pass.
- Chapter lists come from `../kal-imbamaai/corpus/index` via `dart run tool/import_kal_index.dart`;
  never edit `assets/curriculum/boards/*.json` by hand. Skills live in `assets/curriculum/skills.json`.
- Write skills from the textbook (kal-imbamaai `corpus/md`, or the PDF in `corpus/raw` when formulas are garbled).
- Scratch files, logs and screenshots go in `.git-ignore/` (git-ignored).

## Commands
- `make` lists them: `make test`, `make analyze`, `make build`, `make deploy` (build + restart the portal),
  `make status`, `make gen`, `make kal`, `make site` (project page data, docs/data.js).
- The home portal (`tool/serve_web.py`) is live: the family uses it. Never run tests or browser checks
  against it or its store; use a second one: `/usr/bin/python3 tool/serve_web.py --port 8799 --data .git-ignore/test-home.sqlite`.
- After editing `lib/data/db.dart`: `make gen` (it uses Flutter's dart; the Homebrew `dart` on PATH cannot
  resolve flutter_test).
