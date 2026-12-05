# Anatomy — state of the stage

Handoff note for other sessions. Read it before changing anything here: it
records what exists, what was decided and why, what was tested, and what is
still broken. The rules a session must follow are in `ANATOMY.SKILL.md`; this
file is history and status.

## What exists

```
ANATOMY.SKILL.md    machine: contract, loop, prohibitions, gate
README.md           human: why this stage exists
REPORT.md           this file
scripts/probe.zsh   one command -> evidence/<node>/help.txt (blocks: rc, streams, sources)
scripts/expand.zsh  flag + node list -> N evidence files (one flag per tree)
scripts/merge.zsh   nodes of one command -> evidence/merged.<cmd>.txt (dedupe, rc counters)
scripts/check.zsh   table vs merged text -> pass / list of problems
evidence/           scratch: flag, <node>/help.txt, merged.<cmd>.txt
out/                artifacts: <cmd>.anatomy.tsv; out/before/ are older snapshots
```

`evidence/` and `out/` are scratch data, not part of the stage. They are safe to
delete; the scripts recreate them.

## Decisions already made

Do not re-open these without a reason; each was paid for with a real failure.

1. **Scripts never parse help.** Formats differ per command; every attempt to
   parse them in code produced wrong trees (two earlier implementations were
   deleted). Parsing is the model's job; the scripts collect and check.
2. **One flag per tree.** `expand` writes `evidence/flag` on the first run and
   refuses a different flag (rc=2). Mixing `-h` and `--help` across nodes was
   silent before.
3. **Probe runs in an empty temporary directory.** Otherwise `ls -h` listed the
   repository and the artifact depended on where it was started. `--cwd DIR`
   exists for commands that need a project context.
4. **`expand` validates node names before running anything.** `< > [ ] { } ( ) |
   * " ' ` $` and `..`, absolute paths are rejected: a syntax hint like
   `pi <command> --help` would otherwise execute `pi <command>`, which for `pi`
   is a model request. Allowed: `g++`, `python3.11`, `foo_bar`; a trailing `*`
   (docker plugin marker) is stripped.
5. **`merge` keeps the facts and drops the repetition.** One file per command,
   identical bodies become `[тот же текст, что <node>/block N]`, the header with
   rc/streams/sources stays. The summary prints `rc=0` / `rc!=0` counts and the
   tree flag with any node collected by another flag.
6. **`check` is a gate, not advice.** A red gate means no code generation. It
   checks the contract and the text: 11 columns, vocabularies, `source`
   resolves and contains the claimed name, no rows from `rc != 0` blocks except
   the single row of a failed node, no duplicates, `cmd` path ends with its
   name, node coverage both ways.
7. **Table contract** (`ANATOMY.SKILL.md`): `section` is the verbatim heading
   instead of `attrs=global`; `arity` is `none|req|opt` without `multi`
   (repeatability is `attrs=repeatable`); `meta` without brackets;
   `source` is `file:line`.
8. **Depth lives in the text, not in the gate.** A command a block mentions and
   the model does not notice exists in neither `merged` nor the table, so the
   gate cannot see it. Hence the rule: every mentioned command becomes a row
   with `state` (`done` / `pending` / `skipped`), default depth 1.
9. **Two documents, two readers.** `README.md` for humans, `ANATOMY.SKILL.md`
   for the model. The `*.SKILL.md` suffix is a naming convention, not a Pi
   skill: no frontmatter, no package.
10. **This is a stage of `zsh-completion`, not a separate skill.** The contract
    is kept self-contained so it can be extracted later if another consumer
    appears.

## Test history

Two runs of the same one-sentence task, on `pi` and `herdr`, same model
(`deepseek-flash`).

| | before | after the Depth rule |
| --- | --- | --- |
| `pi` | 94 rows, 9 cmd, depth 1 | **104 rows, 19 cmd**, depth 2, gate OK |
| `herdr` | 29 rows, 17 cmd, depth 1 | **342 rows, 99 cmd**, depth 2, gate FAIL on 1 row |

Run 1 showed plain omission, not a depth decision: `evidence/merged.pi.txt`
lines 230–234 list `pi.auth` commands, the table had zero `pi.auth.*` rows while
`pi.auth` was marked `done`. The gate stayed green because the missing nodes
were never collected.

After adding the Depth section, run 2 expanded both trees to level 2. `pi.auth.*`
and `pi.mcp.*` appeared; `herdr` reached 99 nodes, and no level-2 node has
subcommands, so `skipped` rows were not needed.

Two defects in run 2, both from the model's own table builder (a 239-line
`.tmp/gen.zsh` it wrote for itself, since deleted):

- `herdr.config`: literal `$'\t'` instead of tabs, and `source` pointed at line
  23 (`herdr completion`) instead of 24 (`herdr config`). Fixing that single row
  makes the herdr gate green — verified.
- the builder accumulated hardcoded per-command data (node → line numbers, a
  `herdr.config` special case), which is why the line number drifted after a
  re-merge.

Lesson recorded: a helper that needs per-command special cases is a wrong
helper. `check` caught the result; it just was not re-run before the session
ended.

## Known gaps

- **No code generator.** `anatomy.tsv -> _cmd` does not exist. The design notes
  were deliberately removed from `README.md`: they made sessions invent their
  own `gen.zsh`.
- **`out/herdr.anatomy.tsv` fails the gate** on the one row described above. Kept
  as evidence of a real failure, not as a good artifact.
- **`check` cannot see what was never read** (see decision 8). Only the contract
  rule covers that; nothing mechanical.
- **`evidence/` holds leftovers** from earlier runs of other commands (cargo,
  colima, docker, gh, less, ls, openssl, pip3, ssh): 228 directories. Safe to
  delete.
- **No tests or fixtures for the four scripts.** They were exercised only by
  real runs.
- **`out/v1/`** (tables in the pre-`section` format) was deleted by a test
  session; documents no longer reference it.

## How to continue

1. Regenerate `out/herdr.anatomy.tsv` in a clean session and get a green gate;
   keep `out/before/` for comparison.
2. Then decide whether a code generator is worth building at all, or whether the
   model should write `_cmd` from the table with `check` as the gate.
3. When moving the stage into the skill: `scripts/*` → `scripts/anatomy/`,
   `README.md` → a section of the skill README, `ANATOMY.SKILL.md` →
   `references/anatomy.md`; `evidence/` and `out/` do not move (they are runtime
   data of the user's project).
