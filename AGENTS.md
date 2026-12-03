# AGENTS.md

Instructions for Codex and other agents working in this repository.

**Read [`CLAUDE.md`](CLAUDE.md) first and follow it.** It is the single source of
truth for this project's rules, architecture, pose pipeline conventions and
workflow. This file only points to it; if anything here seems to disagree,
`CLAUDE.md` wins.

Also read the rows of [`docs/requirements.md`](docs/requirements.md) for any
requirement ID (ON-, IQ-, RE-, PP-, FC-, HE-, NF-) or decision (D-number,
section 0) that a change cites.

## When reviewing

- Treat any breach of the **Hard rules** in `CLAUDE.md` as a blocking finding:
  diagnosis or cure wording, posture grading, removed or weakened safety advice
  in the disclaimer or the per-exercise pain note (D41), camera frames or
  landmarks stored or sent anywhere, added ML beyond ML Kit pose detection,
  or a form-rule threshold with no cited source and no `TODO(threshold)` mark.
- Check the architecture boundaries: `packages/coach_core` is pure Dart,
  ML Kit types stay in `lib/platform/`, and storage is reached only through
  repository interfaces.
- A loosened guard test (`test/architecture/`,
  `packages/coach_core/test/architecture/`), pre-commit hook or CI check is
  blocking unless the change explains why and the developer agreed.
- If you cannot run `dart test` or `flutter test` (for example in a read-only
  sandbox), say so rather than assuming the tests pass.
