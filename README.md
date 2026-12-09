# (gwz) Agent Skills

Skills I use every day — from development to sorting out my music collection.
They live here as they are, no build step, no rituals.

## Skills

| Skill | What it does |
| --- | --- |
| [`zsh-completion`](skills/zsh-completion/) | Generates artifacts for the zsh completion system: `_command` files wired in through `compinit`. In plain terms, it's those very options and flags that drop down when you hit Tab. |

## Installation

Each skill has its own requirements and its own way of being distributed:
one is installed by cloning into `fpath`, another by copying the directory.
Install per the README inside the skill: `skills/<name>/README.md`.

### With the GitHub CLI

Any skill in this repository can also be installed straight from GitHub with
[`gh skill`](https://cli.github.com/manual/gh_skill) (GitHub CLI 2.90 or newer).
It reads the `skills/*/SKILL.md` layout this repository uses, copies the skill
into the agent's own directory, and records the GitHub source so updates stay
one command:

```sh
gh skill install egorlem/agent-skills zsh-completion --agent cursor --scope user
gh skill list      # what is installed, and from which repository
gh skill update    # refresh from GitHub
```

Supported `--agent` values include `cursor`, `pi`, `claude-code`, `codex`,
`gemini-cli`, `opencode`, and others; `--scope user` installs for the whole
account, `--scope project` into the current repository. `gh skill` is in public
preview, so its command surface may still change.

## Cursor

The repository is a Cursor **multi-plugin repository**: one plugin per skill.
`.cursor-plugin/marketplace.json` at the root lists them all, and each skill
carries its own `.cursor-plugin/plugin.json` next to its `SKILL.md`. A skill's
`SKILL.md` sitting at the plugin root is what Cursor calls a single-skill
plugin, so a skill directory doubles as a plugin without moving files or adding
a build step.

### Install

Install with `gh skill install … --agent cursor` (see
[Installation](#installation)), or copy the plugin directory into Cursor's local
plugin folder by hand:

```sh
git clone https://github.com/egorlem/agent-skills.git /tmp/agent-skills
cp -R /tmp/agent-skills/skills/zsh-completion ~/.cursor/plugins/local/
```

Restart Cursor or run **Developer: Reload Window**, then find the skill under
**Customize → Skills**. On Enterprise, **Allow local plugin imports** must be on
for the plugin folder to be read.

### Adding a skill

1. Put the skill in `skills/<name>/` with `SKILL.md` at its root.
2. Add `skills/<name>/.cursor-plugin/plugin.json` with at least a `name`.
3. Add an entry to `.cursor-plugin/marketplace.json` with the same `name` and
   `"source": "skills/<name>"`.
4. Run `scripts/verify-plugin.zsh`.

### Verifying the layout

```sh
scripts/verify-plugin.zsh
```

The check validates the marketplace manifest, keeps every listed `source` a
relative path that exists, matches each entry against its plugin manifest and
`SKILL.md` frontmatter, keeps the plugin version in sync with the skill's
`package.json`, and reports a skill directory that has no marketplace entry.

---
Maintained by [Egor Lem](https://egorlem.com/). Licensed under **WTFPL Ver. III** (see [LICENSE](https://egorlem.com/wtfpl.txt) for details).
