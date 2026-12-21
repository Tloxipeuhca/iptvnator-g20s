# How IPTVnator validates a pull request

What a change has to pass before the maintainer merges it, and how to run the
same checks locally. Read from the IPTVnator repository (`AGENTS.md`,
`package.json`, `.github/workflows/ci.yml`, `tools/coverage/check-before-pr.mjs`)
on 2026-12-21. The upstream files stay the source of truth; this page is a map.

## 1. Written rules

| File | What it does |
| --- | --- |
| `AGENTS.md` | The repository rulebook, written for coding agents and people alike. Size limits (300 lines target, 400 hard), synthetic data only in fixtures and PR text, no credentials in logs, migrations must keep user data, a `.changes/` note for every visible change, a screenshot for every visible UI change. Capped at 200 lines / 16 KiB, with links to detailed contracts in `docs/`. |
| `.github/pull_request_template.md` | The questions every PR description answers: what and why, release note, screenshot, tests. |
| `docs/architecture/validation-map.md` | Which check proves which kind of change (unit, E2E, performance, i18n, logging). |
| `docs/development/agent-workflow.md` | Review scope: a finding must show a regression the PR introduced; existing bugs are follow-ups. Local review before a push. |

## 2. Local gate: `pnpm run pr:check <base>`

Run on a clean worktree, on the commit to be reviewed. In order:

1. Installed dependencies match `pnpm-lock.yaml` (otherwise it stops at once: "installed dependencies are stale").
2. Performance baselines may only go down against the base.
3. `typecheck:spec`: type-checks every Jest spec (Jest strips types, so tests alone miss type errors).
4. `nx build web`.
5. `perf:initial-bytes:check`: bytes loaded at start-up against a recorded limit.
6. If a file that unit tests cover changed: the whole Tier A unit suite with coverage, the uncovered lines of the patch, then `coverage:health`.

A lock outside the checkout lets only one heavy check run at a time on a PC.

## 3. Remote gate: GitHub Actions (`ci.yml`)

- **Fast gates** (no install, 10 min): release note format; release note required for user-visible changes unless the PR has the `no-release-note` label; `actionlint` on the workflows; what changed, to decide which later jobs run.
- **Lint** of the affected projects, plus `typecheck:ci` (web and Electron entry points).
- **Unit tests and typechecks**: more than 35 repository checks, then the unit suite with coverage uploaded to Codecov. Examples: agent guidance, unused code, function size, `console` usage, font weight scale, Material tokens and theme scope, focus ring, icon names, icon-only button names, form-field defaults, compact text fields, notifications, i18n drift, Playwright task graphs.
- **Initial bytes ratchet** and **Performance journeys**: deterministic counters on launch, open source, playback and search.
- **PR E2E**: Electron end-to-end tests on Linux. macOS and Windows only with the `cross-platform-e2e` label, or in the weekly run.
- Weekly: CodeQL, the full cross-platform E2E, tightening of the performance baselines.

## 4. Ratchets

A ratchet is a counter that may only go down. Each one is a JSON baseline plus a script.

- **Material text fields**: `tools/nx/text-form-fields-baseline.json`. New text inputs must use `app-field` with `appFieldControl`. A migration lowers the entry in the same change.
- **Initial bytes**: a recorded limit for the start-up payload.
- **Performance journeys**: `tools/performance/journey-baselines.json`. A deliberate increase needs the runner's value, a note and the maintainer's `perf-baseline-increase` label.
- **Coverage health**: a source file without a same-name spec produces a warning, not a failure.

## 5. Reviewers

- **Greptile** and **Codex** review the diff and mark findings P1, P2. Re-run Greptile on a new push with a comment `@greptileai review`.
- **Codecov** reports the coverage of the changed lines.
- **The maintainer** decides. A PR may be split on request (here: #2635 channel keys, then #2375 couch mode).

## 6. What blocks and what does not

My reading of the setup, not a statement of upstream policy: CI jobs are the only hard gate that is written down; the review findings are for the maintainer to weigh.

| Blocks the merge | Warns only |
| --- | --- |
| A failed CI job | Coverage health warnings |
| A ratchet that goes up | Codecov patch coverage below the target |
| A missing release note on a visible change | An unresolved P2 finding (read it anyway) |
| An unresolved P1 finding the maintainer agrees with | |

Known noise: some suites hit their 5 s timeout when the whole suite runs in parallel on a loaded machine. Run the failing spec alone before assuming a regression.

## 7. Using this on our own PRs

The usual loop, from the pull request notes in `remote-build-install.md`:

1. Merge `upstream/master`, then `pnpm install --frozen-lockfile`.
2. `typecheck:ci`, `typecheck:spec`, the `ui:*` and `i18n` checks the change touches, and the unit tests of the affected projects.
3. Full `pr:check <master SHA>` in the Docker container (about 10 to 20 minutes).
4. Push, update the description with what was run and what was not, ask Greptile to review.

## 8. Reusing the ideas in other projects

What is worth copying, from smallest to largest:

1. **One short rulebook** (`AGENTS.md`) that links to detailed documents instead of containing them, with a size cap enforced by a script.
2. **One local command** (`pr:check`) that runs what CI runs, so a push rarely fails remotely.
3. **A check that the installed dependencies match the lock file**, to avoid chasing "failures" caused by stale modules.
4. **Ratchets** for anything a codebase should improve but cannot fix in one go: a JSON baseline plus a script that fails when a count goes up and tells you to lower the entry when it goes down.
5. **A PR template that asks for the release note, the screenshot and the tests**, plus a CI gate that enforces the release note.
6. **A review scope rule**: findings must show a regression from the change.
7. **Synthetic data only** in fixtures, docs and PR text.

Do not copy everything at once: the upstream setup grew over a long time and suits a large Angular and Electron codebase. For a small project, steps 1 to 3 give most of the value.
