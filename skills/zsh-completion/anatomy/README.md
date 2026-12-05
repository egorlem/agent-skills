# Anatomy: from `--help` to a structured command tree

Stage 2 of the skill. Turns the free-form help output of a CLI into a
machine-readable description of its commands, options and arguments — with a
source line for every fact. Completions are generated from that description, not
from prose.

## Layout and readers

```
anatomy/
  ANATOMY.SKILL.md     machine: the rules to follow (contract, loop, gate)
  README.md            human: why it exists and how it fits the skill
  scripts/             machine: probe.zsh expand.zsh merge.zsh check.zsh
  evidence/            machine data: flag, <node>/help.txt, merged.<cmd>.txt
  out/                 machine data: <cmd>.anatomy.tsv, before/ snapshots
```

Nothing in `evidence/` or `out/` is written by hand; nothing outside
`ANATOMY.SKILL.md` is read at runtime by a script.

The `*.SKILL.md` suffix is a naming convention, not a Pi skill: it marks the
files a model is expected to read before running anything. There is no
frontmatter and no package here — `anatomy/` is a stage of the skill, not a
skill of its own.

## Why a separate stage

`--help` has no format. Every CLI invents its own: `Usage:` or `USAGE:` or a
sentence ending with `:`; `Options:`, `Global Flags:`, `Other options:`,
`Builtin "x" Commands:`; descriptions on the same line, on the next line, or
wrapped under it. A script cannot decide "this text is help" or "this block is
the true one" without guessing — and every guess breaks on the next command.

Two facts from real commands, both reproducible:

- `colima --help` prints the real help: 1152 bytes, rc=0, stdout.
  `colima --help-all` prints `Error: unknown flag: --help-all` **together with
  the full usage**: 1196 bytes, rc=1, stderr. The error is longer than the help,
  so "take the biggest block" picks the error.
- `docker completion zsh` prints a complete `#compdef docker`, yet `docker
  --help` never mentions `completion`. Absence in the text does not prove
  absence in the program.

So the split is: scripts gather evidence and check facts; the model reads the
text and decides what it means.

## Pipeline

```
probe    one command   -> evidence/<node>/help.txt      (blocks with rc, streams, sources)
expand   list of nodes -> evidence/<node>/help.txt × N  (one flag, no fallbacks)
merge    nodes of one command -> evidence/merged.<cmd>.txt  (dedupe, rc counters)
model    reads merged   -> out/<cmd>.anatomy.tsv        (facts + source)
check    table vs text  -> pass / list of problems
```

Nothing in the pipeline is zsh-specific: only the next stage, code generation, is.

### `probe.zsh`

```
probe.zsh [-o DIR] [-t SEC] [-f FLAG]... [--cwd DIR] <command> [args...]
```

Runs the command once per flag (`--help -h --help-all --usage` by default),
captures stdout and stderr separately, records their sizes, cleans ANSI/CR/BEL
and roff overstrike, deduplicates identical bodies by sha256, and writes one
file:

```
===== block 1/3 | rc=0 | stdout=1152 stderr=0 | sources: colima --help, colima -h =====

Colima provides container runtimes…
```

It runs the command in an empty temporary directory, so the output does not
depend on where `probe` was started (`ls -h` used to list the repository). Use
`--cwd DIR` when a command genuinely needs a project context.

It never decides which block is the truth, and it never runs anything except
the command with a help flag.

### `expand.zsh`

```
expand.zsh [-o DIR] [-t SEC] [--force] <flag> <node>...
```

The flag is mandatory and goes first: the choice is made on the `probe` step and
is passed through, never re-derived. Nodes are paths (`pi.auth.login`) or argv
(`pi auth login`); the two are equivalent.

- one tree, one flag: the first run writes `DIR/flag`, a later run with a
  different flag is refused (rc=2) instead of silently mixing sources;
- `skip` only when the existing `help.txt` was made with this exact flag;
  otherwise the node is rebuilt;
- node names are validated before anything runs: `< > [ ] { } ( ) | * " ' ` $`
  are rejected (they come from syntax hints such as `pi <command> --help`, and
  would otherwise be executed as arguments), as are `..` and absolute paths;
- everything else is allowed: `g++`, `python3.11`, `foo_bar`; a trailing `*`
  (docker plugin marker) is stripped.

### `merge.zsh`

```
merge.zsh [-o FILE] <DIR> <command>
```

Collects `<command>` and `<command>.*` nodes into one file for the model, root
first, then by depth and name. Identical bodies are replaced with
`[тот же текст, что <node>/block N]` while the block header (rc, streams,
sources) is kept — this is also how aliases show up. Reports `nodes`, `blocks`,
duplicates, `rc=0` / `rc!=0` counts, and the tree flag with a list of nodes
collected by a different flag.

### `check.zsh`

```
check.zsh [-t TABLE] [-m MERGED] <DIR> <command>
```

Mechanical gate between the model and code generation. Verifies the contract of
`ANATOMY.SKILL.md`: 11 columns, closed vocabularies, `source` resolves to an existing
line that actually contains the claimed name, no rows taken from blocks with
`rc != 0` (except the single row of a failed node), no duplicates, `cmd` path
ends with its first name, and the node sets of the table and the merged file
match. Exit 0 only when nothing is wrong.

## The artifact

`out/<cmd>.anatomy.tsv`, one row per fact:

```
path  kind  names  arity  meta  values  desc  section  source  attrs  state
```

Contract, vocabularies and examples: `ANATOMY.SKILL.md`. The short version:

- every row carries `source` as `file:line` — no source, no fact;
- unknown is `-`, never a guess;
- `section` is the verbatim heading (`Options:`, `Global Flags:`), so
  "global" is a fact rather than a judgement;
- `state` exists only for `cmd` rows and is derived from the tree
  (`done`, `pending`, `skipped`, `failed`).

## What it guarantees

- **No invention.** A row exists only if a line of help says so.
- **No silent mixing.** One tree, one flag; a mismatch is an error.
- **Reproducibility.** Empty cwd, fixed locale, dedupe by content.
- **Honest dead ends.** `ls` has no help at all (`--help` → `unrecognized
  option`, `-h` → a directory listing); `ssh` returns only a synopsis as an
  error (rc=255, stderr). Both end as a single row with `state=failed`, not as
  a fabricated option list.
- **Explicit depth.** A command that is not expanded is still a row with
  `state=skipped` — nothing quietly disappears, and the default depth is 1.
- **Visibility.** The merged file keeps rc, streams and sources for every
  block, so a wrong decision is visible instead of hidden.

## What it does not do

- it does not generate completions;
- it does not parse help text (that is the model's job);
- it does not tell whether a command *has* a generator — only whether the
  help text mentions one (`docker` is the known counterexample);
- it does not check whether the facts are correct against the program's
  behaviour, only that they are consistent with the text.


## Where it sits

```
1. preflight   scripts/preflight.zsh          fpath, target, gates
2. anatomy     scripts/anatomy/*              evidence -> anatomy.tsv -> check
3. verify      scripts/verify/*               lint, compinit, real TAB
```

The anatomy stage is written as a self-contained contract so it can be moved
into a separate package if another consumer appears (bash/fish completions,
docs). Until then it lives inside this skill: one package, one release.
