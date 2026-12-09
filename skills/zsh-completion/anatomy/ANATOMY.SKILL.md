# Anatomy — machine instructions

Read this file before touching `scripts/`. It is not a skill package manifest:
the `*.SKILL.md` suffix only marks files the model must read at runtime.

Stage 2 of the skill: help text → structured description of commands, options
and arguments. Code generation happens later, from the table, not from prose.

## When to use

Use it when you need a machine-readable description of a CLI: to generate
completions, documentation or tool schemas. It does not generate completions
itself and does not verify a CLI's behaviour.

## Domain

One command, help flags only: `--help`, `-h`, `--help-all`, `--usage`.
Word forms (`help`, `cmd help <sub>`, `cmd <sub> help`) are never used: they are
subcommands and can execute the command. For `pi`, the word `help` becomes a
message to the model; for `ls`, `-h` prints a directory listing.

## Knowledge rule

The only input is the files produced by the scripts. Never run anything "to
look": no `man`, no `<cmd> completion`, no repeated `--help`, no `<cmd> help`.

The fact that `colima` has a generator is visible only in `colima --help`
(`completion  Generate completion script`). Running `colima completion zsh` is
verifying a finding, not learning one.

## Pipeline

```zsh
scripts/probe.zsh  [-o DIR] [-t SEC] [-f FLAG]... [--cwd DIR] <command> [args...]
scripts/expand.zsh [-o DIR] [-t SEC] [--force] <flag> <node>...
scripts/merge.zsh  [-o FILE] <DIR> <command>
scripts/check.zsh  [-t TABLE] [-m MERGED] <DIR> <command>
```

`DIR` defaults to `./evidence` for `expand`; evidence layout:

```
evidence/
  flag                      the single help flag of this tree
  <node>/help.txt           blocks: rc, stream sizes, sources
  merged.<cmd>.txt          what you read
out/
  <cmd>.anatomy.tsv         what you write
```

## Loop

```
1. scripts/probe.zsh -o evidence/<cmd> <cmd>
2. read evidence/<cmd>/help.txt, choose one block, name its flag
3. scripts/expand.zsh <flag> <direct subcommands as nodes…>
4. read the new evidence/<cmd>.<sub>/help.txt files, extract facts
4b. for every block you just read: list the commands it mentions and give each
    one a `cmd` row — `done`, `pending` or `skipped` (see Depth)
5. scripts/merge.zsh evidence <cmd>
6. read evidence/merged.<cmd>.txt, write out/<cmd>.anatomy.tsv
7. scripts/check.zsh evidence <cmd>     ← gate; repeat 3–6 while it fails
```

The flag is chosen once, in step 2, and then only passed on. It is stored in
`evidence/flag`; passing a different one is an error, not a switch.

Stop only when every command mentioned in every block you have read carries a
`state` — `done`, `pending`, `skipped` or `failed`. A command that is silently
absent is the failure mode this rule exists to prevent: see Depth.

## Three conclusions after the first file

1. **Generator.** The text mentions a `completion` subcommand → `found`, plus
   the exact command. No mention → `not found in text`. That is a statement
   about the text, not about the program: `docker completion zsh` works while
   `docker --help` never mentions `completion`.
2. **Source.** Which block is the real help; which flags produced the same
   text; which were rejected and why (rc, stream, first line).
3. **Entry point.** `generator output` | `help text → structure` |
   `not enough data`.

## Depth

Every command a block mentions must end up in the table as a `cmd` row with a
`state`. A command you did not notice exists in neither `merged` nor the table,
so `check` has nothing to compare and the gate stays green on an incomplete
anatomy. That is why this rule is written here and not enforced in code.

Policy:

- default depth is **1**: the root plus its direct subcommands;
- `done` — the block was probed and parsed; `skipped` — deliberately not
  expanded (depth limit, service name); `pending` — queued for the next pass;
- stopping at depth 1 means every command listed in a depth-1 block becomes a
  row with `state=skipped`. It costs nothing: no `probe` runs for those rows;
- going deeper is allowed: expand that list, parse the new blocks, mark them
  `done`, and repeat.

Choosing the depth is your call, as long as the choice is written down: expanded
nodes are `done`, the rest are `skipped`. For scale, one `probe` of a node costs
0.13–0.18 s, so expanding a hundred subcommands is 15–20 s — cheap enough that
"skip and declare" is a choice, not a necessity. On `herdr`, depth 1 leaves 82
commands unexpanded; declaring them `skipped` is honest but makes the anatomy
one level deep by design.

Extracting the command names is your job — the scripts do not parse help. The
format differs per command; one shape, for `herdr server`:

```zsh
awk '/^Commands:/{f=1;next} f&&/^$/{f=0} f&&/^  [a-z]/{print $1}' \
  evidence/herdr.server/help.txt
```

Then each name becomes `path=<parent>.<name>`, `kind=cmd`, and a `state` from
the policy above. A row with `state=skipped` still needs a `source` line — the
line in the block where the command is listed.

## Choosing the block

Use the facts in the block header, not the size:

- `rc=0`, text in stdout → candidate;
- `rc≠0`, text in stderr → nearly always an error answer (`unknown flag`,
  `illegal option`, `Invalid command`);
- identical blocks (several flags in `sources:`) are one fact, not several;
- an error answer can include the full usage (`gh`, `pip3`) — the first lines
  give it away;
- a block can be a man page (`less`): then `section` comes from man headings
  (`OPTIONS`), not from prose.

Size is not a criterion: `colima --help` is 1152 bytes (rc=0, stdout, real
help) while `colima --help-all` is 1196 bytes (rc=1, stderr, error + usage).

## The artifact: `out/<cmd>.anatomy.tsv`

Tab-separated, header exactly:

```
path	kind	names	arity	meta	values	desc	section	source	attrs	state
```

| column | meaning | values |
| --- | --- | --- |
| `path` | `cmd`: its own path; `opt`/`arg`: the owning command | `pi`, `pi.auth.login` |
| `kind` | fact type | `cmd` \| `opt` \| `arg` |
| `names` | `cmd`: names and aliases; `opt`: all forms; `arg`: metavar | `build,b`, `-l,--local` |
| `arity` | whether a value is required | `none` \| `req` \| `opt` |
| `meta` | value name, **no brackets** | `pattern`, `N`, `-` |
| `values` | enumerated values, if the text gives them | `text,json,rpc` \| `-` |
| `desc` | description from the same block, continuations joined by a space | text \| `-` |
| `section` | **verbatim** heading the fact sits under | `Options:`, `Global Flags:`, `Builtin Commands:`, `-` |
| `source` | where the fact comes from | `merged.pi.txt:27` |
| `attrs` | closed vocabulary | below \| `-` |
| `state` | `cmd` only; `-` otherwise | `done` \| `pending` \| `skipped` \| `failed` |

### `attrs` vocabulary

`repeatable`, `deprecated`, `equals`, `hidden`, `alias_of:<path>` — several
values separated by commas. `global` and `arity=multi` do not exist:
globality is the `section` (`Global Flags:`), repeatability is
`attrs=repeatable`.

### Rules

1. `source` is mandatory: `file:line`, the file being the merged file name.
2. Unknown is `-`, never a guess.
3. `arity` comes from the text: `<X>`/`=X` → `req`, `[X]` → `opt`, no metavar
   → `none`.
4. `meta` is the bare name: `<CODE>` → `CODE`, `[N]` → `N` with `arity=opt`.
5. `section` is verbatim, with its colon. No normalisation (`options:` stays
   `options:`). If the block has no sections (a one-line usage), use `-`.
6. `cmd` rows: `path` is the child path (`cargo.build`), `names` are names
   only (`build,b`).
7. `desc` joins continuation lines with a space; an ellipsis in the text stays.
8. A row exists only if a line of the merged text says so.

### Prohibited

- rows whose `source` line lies in a block with `rc != 0` — that is an error
  answer, not help. The single exception: the `cmd` row of a `failed` node;
- more than one row for a `failed` node: no `opt`/`arg` rows under it;
- silently dropping a command that a block lists (see Depth);
- creating helper scripts, parsers, or any file other than
  `out/<cmd>.anatomy.tsv`;
- duplicates of `path`+`kind`+`names`;
- invented `values` or `desc`;
- `attrs=global`, `arity=multi`;
- `meta` in brackets, `source` without a file name.

## Dead ends

| situation | answer |
| --- | --- |
| every block is an error (`ls`) | one node row with `state=failed`, zero facts; legitimate options: a system `_cmd` in `fpath`, `man` |
| only a synopsis as an error (`ssh`) | same: `failed`, no invented options |
| the help is a man page (`less`) | parse as man: `OPTIONS`, pairs `-x, --long` |
| a generator is mentioned (`colima`) | prefer the generator output; the help-derived structure is only a fallback |
| `rc=1` but the text is real help (`npm`) | the exit code is not a signal; read the content |

## The gate

`scripts/check.zsh` verifies mechanically and must pass before code
generation:

1. exactly 11 columns and the exact header;
2. vocabularies: `kind`, `arity`, `attrs`, `state`;
3. `state` only on `cmd` rows, from `done|pending|skipped|failed`;
4. no `global`, no bare `multi` in `attrs`; `alias_of:` needs a target;
5. `meta` and `values` without brackets;
6. `values` present → `arity` is not `none`;
7. `source` parses as `file:line`, the file is the merged file, the line exists;
8. the cited line contains the claimed name or `meta`;
9. rows from `rc != 0` blocks only for a `cmd` row with `state=failed`;
10. no duplicates of `path`+`kind`+`names`;
11. for `cmd` rows the last path component equals the first name;
12. node coverage both ways: every `##### node:` in merged appears in the
    table, and every `cmd` path exists in merged.

Exit codes: `0` clean, `1` problems printed, `2` missing files or bad usage.
A red gate means no code generation: a half-empty completion that looks
working is worse than none.

## You write the table

The table is written by you, by hand, into `out/<cmd>.anatomy.tsv` with your
file-writing tool. No helper scripts, no throwaway parsers, no generated files.
Two attempts at a generic parser failed the same way: hardcoded line numbers,
per-command special cases, and a 1084-row table built from a 47-line help.

Reading aids are allowed: `sed -n '100,140p'`, `grep -n`, `awk` to see a range
of lines or to find a line number. Writing is not: no redirection into `out/`,
no script that emits rows. If a helper ever needs `if $cmd == X` or a table of
«node → line», the helper is wrong — delete it and write the rows yourself.

If the table feels too large to write by hand, the scope is wrong, not the
process: take depth 1 with `state=skipped` for the rest (see Depth) instead of
building a generator.
