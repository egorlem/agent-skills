# Scripts

Repository-level tooling, not part of any skill.

| Path | Role |
| --- | --- |
| `publish.zsh` | build an npm package from a skill and publish it |
| `verify-plugin.zsh` | check the Cursor marketplace manifest and every listed plugin |

## Plugin layout

Each skill under `skills/` is also a Cursor plugin: it carries
`.cursor-plugin/plugin.json` next to `SKILL.md`, and the repository root lists
it in `.cursor-plugin/marketplace.json`. Run the check after touching either:

```sh
./scripts/verify-plugin.zsh
```

It validates the marketplace manifest, rejects absolute and `..` sources,
matches every entry against its plugin manifest and `SKILL.md` frontmatter,
keeps the plugin version in sync with the skill's `package.json`, and reports a
skill directory that has no marketplace entry.

## Distribution to Cursor

Cursor plugins ship from Git repositories, so there is no build or publish step
here: push the branch, then either import the repository as a team marketplace
under **Dashboard → Plugins & MCPs → Team marketplaces** (Teams and Enterprise)
or submit it for review at
[cursor.com/marketplace/publish](https://cursor.com/marketplace/publish).

GitHub CLI 2.90 or newer also installs skills straight from the repository
(`gh skill install egorlem/agent-skills <skill> --agent cursor`), and
`gh skill publish --dry-run` validates the skill trees before you push.

## Publishing

A skill is not published from the repository root. Each skill owns its npm
metadata in `skills/<skill>/package.json`; `publish.zsh` copies the directory to
a clean build location and publishes it as-is (no generated `package.json`):

```sh
./scripts/publish.zsh --no-publish   # build only, print tarball contents
./scripts/publish.zsh --dry-run      # full npm publish --dry-run
./scripts/publish.zsh                # publish to npm
```

| Option | Default | Meaning |
| --- | --- | --- |
| `--skill <name>` | `zsh-completion` | directory under `skills/` |
| `--tag <tag>` | `latest` | dist-tag |
| `--access <level>` | `public` | `public` or `restricted` |
| `--no-publish` | | build and list contents only |
| `--dry-run` | | `npm publish --dry-run`, no upload, no auth |
| `--force` | | publish even if the version already exists |

What lands in the tarball is decided by the `files` field of the skill's
`package.json`. `.DS_Store`, `._*`, and `.git/` are stripped from the copy.

The build directory is `.tmp/npm/<skill>` (ignored by git) and is recreated on
every run. If a skill has no `README.md`, a minimal package README is generated
from the `description` in its `package.json`.

Before publishing, the script checks that the version is not already in the
registry and that npm is logged in (`npm login`). Version bumps are not part of
the script: bump `version` in `skills/<skill>/package.json`, keep
`metadata.version` in `SKILL.md` in sync (a mismatch is reported as a warning),
then publish.
