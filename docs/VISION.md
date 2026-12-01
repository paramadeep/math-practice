# MathMe — Vision

> One file that says *what we are building, for whom, and why it matters*.
> Technical specifics live in [`DESIGN.md`](DESIGN.md); *how* we build it lives in
> [`IMPLEMENTATION.md`](IMPLEMENTATION.md).

---

## 1. The problem

Tamil Nadu's Samacheer Kalvi curriculum asks students to *think*: compare rationals,
solve equations, apply proportionality, read graphs, prove a geometry result.
But fluency is the gate. A student who is slow with fractions never gets to the
concept, because they are still grinding `3/4 + 1/2` arithmetic while the rest of
the class is reasoning about why it works.

Meanwhile, the tools that exist are of two kinds:

* **Drill tools** (Mad Minute, Math Minute): fast, fun, tuned for fact fluency.
  But they are a *flat list of skills* — no syllabus, no map, no direction.
  "You did 14/20" does not tell a 7th-grader *what they are missing*.
* **Textbooks and worksheets**: aligned to the syllabus, but static, one-size,
  and give no feedback until a teacher marks it.

**Nobody has joined the two.** The drill tool that knows your syllabus.

## 2. The vision

> **MathMe turns a Tamil Nadu student's mathematics practice into a *map*:
> it shows exactly where they stand against the Samacheer Kalvi syllabus,
> what complexity they should hold on each skill, and gives them a path —
> and a practice platform — to close every gap.**

**Syllabi:** Samacheer Kalvi (Tamil Nadu State Board) and NIOS (open
schooling). The map works the same way for both; only the syllabus data changes.

Three layers, one app:

### Layer 1 — The Game *(the engine of habit)*
A timed, configurable math game borrowed honestly from Math Minute: pick your
operations, difficulty, number types, format and timer; answer as fast as you
can; watch the green/yellow/red grid. Instant feedback, keyboard on desktop,
tap on mobile. This is the *habit* layer — the thing they open every day.

### Layer 2 — The Map *(the layer nobody else has)*
The Samacheer Kalvi syllabus, unfolded into a tree of **atomic skills**, each one
carrying:

* a **complexity ladder L0→L5** — Recall, Procedural, Conceptual, Application, Mastery
* a **target level** — *the complexity a student should hold* by the end of that unit
* the student's **actual standing**, computed from their own attempts

The Map answers, per unit and per term: *"By the end of Term II you should hold L3
on Rational Number Arithmetic. You currently hold L2. Here is the 12-minute path."*
It is a heat map, a gap analysis, and a progress report — and it can be printed
and shown to a parent or teacher.

### Layer 3 — The Path *(the layer that closes gaps)*
A prerequisite-gated practice platform. The app picks the skill that will unblock
the most downstream learning, generates a session at the student's current level,
ratchets difficulty up when they are fast and correct and down when they struggle,
and propagates the result forward: getting strong in Rational Numbers visibly
unlocks and lifts Exponential Equations downstream. Plus spaced repetition so
what they gained last month is still there today.

## 3. Who it is for

| Persona | What they need | What MathMe gives them |
|---|---|---|
| **Student (Gr 1–12)** | "Where am I? What do I do next? Don't waste my time." | A map, a next action, a 60-second drill, a streak they want to keep |
| **Parent** | "Is my child actually improving? Where should I help?" | A one-screen progress report, per-skill standing, printable |
| **Teacher** | "Where is my class weak? What should I reteach?" | Class view (Stage 2), per-skill heat map, error profiles, worksheet generation tuned to the gap |
| **Homeschool / tutor** | "A full syllabus practice plan, one student at a time." | Curriculum-driven path, adaptive difficulty, full attempt history |

## 4. Principles

1. **No account, no network, no ads — Stage 1.** The app is fully functional
   offline on a single device. Privacy and reliability beat features.
2. **The syllabus is the spine.** A feature exists only if it maps to a skill or
   to the student's standing in a skill.
3. **Complexity, not just correctness.** A right answer computed by luck is not
   mastery. Level, speed and method all count.
4. **Current standing, not lifetime best.** Mastery decays; we show peak *and*
   current so a strong month never lies about today.
5. **Mistakes are data.** We record *which* wrong answer was chosen, so we can
   teach the specific misconception instead of lowering a number.
6. **One codebase, every screen.** Flutter, so a phone in a school bag and a
   laptop at a desk run the same app.
7. **Derived data is never the source of truth.** Mastery is recomputed from raw
   attempts, so sync never has to resolve conflicts on the thing users care about.
8. **English first.** One language done well. Mathematical notation stays
   language-neutral, so other languages can be added later.

## 5. What success looks like

**For a student:**
* Opens the app because the drill is fun and fast — not because a teacher said so.
* Can say, in one sentence, *"I'm strong in fractions, weak in word problems."*
* Always knows the **one thing** to practise next.
* Never does a drill that is too easy (bored) or too hard (humiliated).

**For a teacher:**
* Opens a student's map and immediately sees the 3 skills that need reteaching.
* Generates a worksheet targeted at exactly those gaps.

**For the product:**
* Stage 1 is a complete, shippable, self-contained app on 6 platforms.
* Stage 2 (accounts + sync) is an additive backend, not a rewrite.
* The curriculum format lets any teacher author a syllabus map for their own
  school without a developer.

## 6. Non-goals (Stage 1)

* No video lessons, no chat, no teacher-graded assignments, no LMS.
* No live multiplayer (the *feel* is preserved via shareable result grids; live
  leaderboards are Stage 2).
* No native-Android-only features; desktop and mobile parity.
* No scraping of paid content — the curriculum is authored/verified, and the
  printable materials are generated by us.

## 7. The shape of the finished thing

```
HOME
├── Today          → streak, one recommended drill, daily challenge
├── The Map       → syllabus tree, heat map, gaps, "what you should hold"
│   ├── Unit view → skills, ladder vs target, error profile
│   └── Skill view→ ladder, attempts, "practise this"
├── The Path      → unlock tree, next unlock, weekly goal, reviews due
├── The Game      → settings → timed run → results grid → review
├── Practice      → single-skill drills (times tables, decimals, PEMDAS…)
├── Printables    → worksheets, charts, flashcards (PDF)
└── Profile       → learner, grade, settings profiles, backup, sync (S2)
```

## 8. The one-sentence pitch

> **MathMe is the math practice app that knows your syllabus (Samacheer Kalvi or NIOS):
> it maps every skill to the complexity you should hold, shows you exactly where
> you stand, and gives you a path — and a game — to move forward.**
