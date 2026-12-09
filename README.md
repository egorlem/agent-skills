# (gwz) Agent Skills

Skills I use every day — from development to sorting out my music collection.
They live here as they are, no build step, no rituals.

## Skills

| Skill | What it does |
| --- | --- |
| [`zsh-completion`](skills/zsh-completion/) | Generates artifacts for the zsh completion system: `_command` files wired in through `compinit`. In plain terms, it's those very options and flags that drop down when you hit Tab. |

## Installation

There's no single instruction for all of them. Each skill has its own
requirements and its own way of being distributed: one is installed by cloning
into `fpath`, another by copying the directory. Install per the README inside
the skill: `skills/<name>/README.md`.

## Cursor

The repository is a Cursor **multi-plugin repository**: one plugin per skill.
`.cursor-plugin/marketplace.json` at the root lists them all, and each skill
carries its own `.cursor-plugin/plugin.json` next to its `SKILL.md`. A skill's
`SKILL.md` sitting at the plugin root is what Cursor calls a single-skill
plugin, so a skill directory doubles as a plugin without moving files or adding
a build step.

### Install

With GitHub CLI 2.90 or newer, install the skill straight from this repository:

```sh
gh skill install egorlem/agent-skills zsh-completion --agent cursor --scope user
```

`gh` copies the skill into `~/.cursor/skills/` and records its GitHub source, so
`gh skill update` can refresh it later.

Or copy the plugin directory into Cursor's local plugin folder by hand:

```sh
git clone https://github.com/egorlem/agent-skills.git /tmp/agent-skills
cp -R /tmp/agent-skills/skills/zsh-completion ~/.cursor/plugins/local/
```

Either way, restart Cursor or run **Developer: Reload Window**, then find the
skill under **Customize → Skills**. On Enterprise, **Allow local plugin imports**
must be on for the plugin folder to be read.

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
