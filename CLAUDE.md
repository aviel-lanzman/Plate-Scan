# PlateScan: working rules for agents

General rules for writing, testing and finishing code are the owner's global ones (`~/.claude/code-quality.md`,
`~/.claude/git-workflow.md`). This file holds only what is unique to this repo.

## Checks (clean before every pull request)
- Format: `dart format --output=none --set-exit-if-changed lib test`
- Lint and types: `flutter analyze` (rules in `analysis_options.yaml`)
- Tests: `flutter test` (the full suite is a heavy job: `~/.claude/tools/heavy run`); while developing, run the
  test files you changed.

## Git
- Task PRs go into `master`, the default branch. Merging into it, tags and store releases only on the owner's word.

## Product rules
- UI text is Hebrew, right to left, written inline. Text the user reads is approved by the owner.
- Everything the app sends off the device is described in `docs/privacy-policy.html`. A change to what is sent
  updates that page (Hebrew and English parts) and is flagged to the owner, who updates the Google Play
  data-safety form.
