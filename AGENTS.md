# GMAF workspace

A workspace, not a codebase: the repository list, the mise tasks that clone,
build and run the repositories together, and shared agent instructions and
skills for GMAF (Generic Multimedia Analysis Framework) and GMAF-MVR. Code
lives in the repositories listed in `repos.txt`, all under `marquies` on
GitHub. `README.md` is the human-facing document and wins for anything a
person reads, such as setup and the task reference; do not duplicate it here.

## Layout

```
repos.txt               student mode: the public repositories
repos.maintainer.txt    maintainer mode: the private twins instead
mise.toml               tools, environment and tasks
mise.maintainer.toml    maintainer overrides, loaded with MISE_ENV=maintainer
scripts/                implementation of the mise tasks
repos/                  student checkouts, created by `mise run clone`, gitignored
repos-maintainer/       maintainer checkouts, gitignored
.agents/skills/         team skills
```

## Repositories

`repos.txt` and `repos.maintainer.txt` are the repository set and the only
place it is written down. Each line is `name|git_url|kind|default_branch|
description`, where `kind` is `maven`, `node`, `cmake` or `python-maven`. Read
them before answering anything about a repository: what it is, where it lives
and which branch is its default.

- `gmaf-mvr-semantics`, `gmaf-mvr-service` and `gmaf-mvr-ui` are private;
  `repos.txt` lists their public twins with a `-public` suffix. Everything
  else is public. Maintainer mode keeps the private checkouts in
  `repos-maintainer/` and their Maven artifacts in `.m2-maintainer/`, because
  both twins publish the same `groupId:artifactId:version`.
- `GMAF` and `gmaf-mvr` are libraries the other Maven repositories build
  against. `mise run build-order` prints the dependency order read from the
  `pom.xml` files; `mise run build` builds in that order.

## Working in a repository

A repository's own `AGENTS.md` overrides anything here. This file says how the
repositories relate; each repository describes itself.

GMAF reads `conf/`, `resources/` and `dictionary/` relative to the working
directory, and loads plugins and strategies by class name from
`conf/plugin.config` and `conf/gmaf.config`. Search `conf/` and the other
checkouts for a class name before calling the class unused. Personal settings
go in the git-ignored `conf/gmaf.local.config`; `conf/gmaf.config` holds the
shared defaults and never a machine-specific path.

### Think before coding

Do not assume, do not hide confusion, surface tradeoffs.

- State assumptions explicitly. If uncertain, ask.
- If several interpretations exist, present them rather than picking silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop, name what is confusing, and ask.

### Read before you write

Read the exports, immediate callers and shared utilities before adding code.
"It looks orthogonal" is dangerous. If a structure's reason is unclear, analyse
it; if it stays unclear, ask.

### Simplicity first

The minimum code that solves the problem, nothing speculative. No features
beyond what was asked, no abstractions for single-use code, no configurability
nobody requested, no error handling for impossible states. If 200 lines could be
50, rewrite it. If a senior engineer would call it overcomplicated, simplify it.

Use a model for classification, design, summarization and extraction. Not for
forwarding, iteration or deterministic transformation: if code can answer, code
answers.

### Conventions

Conform to the codebase even where personal preference differs. If a convention
is genuinely harmful, say so; never silently fork it.

### Fail loudly

"Completed" is wrong if anything was silently skipped. "Tests pass" is wrong if
any were skipped. Indicate uncertainty by default rather than hiding it.

### User interfaces

A control that starts an action which can take longer than 100 ms shows that
it is working from the moment it is pressed until the action completes or
fails: a busy state on the control itself, disabled against repeat presses,
and a visible error if it fails.

## Leave it cleaner

Whatever gets touched comes out more adherent to these rules than it went in:
code, comments, structure, `README.md` freshness, the factual correctness of
everything stated. Documentation that can be shortened must be, as soon as it is
encountered, wherever the code itself can carry the truth instead.

Never write, and delete on sight:

- task references, todo-list items, implementation waves, phases or cycles from
  an agent session
- references out of scope for the repository being worked in, especially in
  public repositories: private repositories, private issue trackers, internal
  PRs, code lines in other repositories
- environments named, addressed or shaped in detail
- SPDX headers or copyright lines on new files, unless preserving them from an
  external source or the repository explicitly requires them

Only GitHub issues and PRs that are themselves public may be referenced from a
public repository.

Do not invent new `.md` files. Write documentation when asked for it.

## Tests

Write tests at every level the repository has. A test proves correctness, not a
green light: it must fail without the change and pass with it, and capture why a
behaviour matters, not only what it does. A test that cannot fail when the logic
changes is broken. Update tests that drifted; delete fully outdated ones.

## Typography

ASCII only, everywhere, including commit messages, PR descriptions, code
comments and prose. No em-dash, en-dash, typographic quotes, arrows, ellipsis
character or non-breaking spaces. Use `-`, `--`, `"`, `'`, `->`, `...`.

## Documentation

State facts, do not speculate. Describe what a component does and needs, not what
it "should be used for". Do not invent API behaviour: if it cannot be verified
from the source, a run, or authoritative documentation, leave it out.

## Commits and PRs

Conventional Commits with a scope matching the area changed. Cross-cutting
changes use `chore:`, `ci:`, `build:` or `docs:` without a scope. Breaking
changes take `!` or a `BREAKING CHANGE:` footer. Subject at most 72 characters,
imperative mood, body wrapped at 72. Prefer small, focused commits.

A message documents why the change exists, in terms still useful read alone
years later. The same rules apply to PR descriptions.

- Explain why. The diff shows what.
- Stay scoped to this repository and this change. No speculation about upstream,
  downstream or follow-ups. Name a deliberate omission only when it matters for
  understanding the change.
- Reference another repository only when its state is the direct reason for the
  change, such as a dependency bump or a pinned API contract.
- Declarative facts, no pronouns, no addressing a reader.
- No narration of what was tried first or what failed.
- No filler verbs without specifics.
- No checklists, summary or test-plan sections, marketing phrasing or emojis.
- No tool-authored `Co-Authored-By:` trailers.
- Cross-reference an issue only when it is itself the reason for the change.

## Merging

The repositories default a squash merge's commit message to the branch's
commit messages, so the squashed commit body records how the change was built.
Merge commits and rebase merges are enabled as well; use squash.

- Merge with the squash button or `gh pr merge --squash`.
- Leave the prefilled body alone. Once the branch is deleted it is the only
  record of how the change was built.
- Never pass `--subject`, `--body` or `--body-file`, nor `commit_title` or
  `commit_message` to the merge API: each one replaces that body.

## Releases

The Maven repositories release from a pushed tag such as `v1.0.7`: their
`.github/workflows/release.yml` builds that commit, publishes the version to
GitHub Packages and creates a GitHub Release. Merging is not a release. Read
the repository's `release.yml` before tagging; some publish only from the
private twin.

## Changing the workspace

`README.md` and `AGENTS.md` may go straight to `main` after a rebase; force
pushing `main` is never allowed. Everything else in the workspace goes through a
PR, because the team needs the heads-up. Other repositories follow their own.

Changing the repository set means editing `repos.txt`, `repos.maintainer.txt`
or both.

Students run the tasks on Windows, macOS and Linux. mise runs a task through
`cmd.exe` on Windows, so a task that runs a script also needs a `run_windows`
entry going through `scripts\bash.cmd`, which finds Git Bash. The CI workflow
`.github/workflows/tasks.yml` runs the tasks on all three systems.

## Memory

claude-mem memory is one person's, local and written by a model: never a
source of truth or cited to a teammate, and checked before it is acted on.
Its redaction relaxes no secrets rule: print no secret into a session, and
wrap what the user wants used but not kept in `<private>` tags.

## Harness notes

Start sessions at the root of this workspace, so `mise.toml`, these
instructions and the skills apply. Start sub-agents and teammates there as
well and pass repository paths in the task: a harness that runs them as
separate sessions gives each one the parent session's current working
directory, and a session started inside `repos/<name>` sees none of this.

Skills live in `.agents/skills/<name>/SKILL.md` per the Agent Skills spec.

The `desloppify` skill is desloppify 1.0's skill document, the version
`mise.toml` pins, under a section written for GMAF. Refresh desloppify's part
when the pin changes. Run a code-health scan through that skill, from inside
`repos/<name>`.

Claude Code specifics: `CLAUDE.md` stays a one-line `@AGENTS.md` import.
Path-scoped instructions belong in `.claude/rules/` with `paths:` frontmatter.
Personal uncommitted notes go in `CLAUDE.local.md`.
