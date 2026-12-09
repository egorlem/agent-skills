# Changelog

All notable changes to this package are documented here. Versions follow [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Added

- Cursor plugin manifest (`.cursor-plugin/plugin.json`) in the skill directory, so the skill installs as a single-skill plugin with no build step.
- `.cursor-plugin/marketplace.json` at the repository root, listing every skill as its own plugin for Cursor multi-plugin repositories.
- `scripts/verify-plugin.zsh` checks the marketplace manifest, each plugin's manifest, source path, `SKILL.md` frontmatter name, and version agreement with the skill package, and reports a skill directory missing from the marketplace.

### Documentation

- The root and skill READMEs document both Cursor routes — `gh skill install` with GitHub CLI 2.90 or newer, and copying the plugin directory into `~/.cursor/plugins/local` — plus the layout the marketplace manifest expects; maintainer distribution notes live in `scripts/README.md`.

## [1.3.0] - 2026-11-30

### Added

- DeepSeek Harness bundle: `package.json` declares `dsh.bundle.patch`, and the shipped `cordis.patch.yml` mounts the filesystem skill provider at the profile's `@egorlem` scope. Installing the npm package in a DSH profile registers `zsh-completion` without extra configuration.

### Documentation

- README documents the DeepSeek Harness install next to the Pi and npm installs.

## [1.2.2] - 2026-11-26

### Added

- Pi manifest (`pi.skills: ["./SKILL.md"]`), so `pi install` registers the skill automatically.

### Changed

- Repository and issue URLs point at `egorlem/agent-skills`.
- npm keywords now describe the Pi package.

### Documentation

- README documents installation for Pi and other agents.

## [1.2.1] - 2026-11-26

### Changed

- Skill renamed from `gwz-zsh-completions` to `zsh-completion`.
- Generated completions must not call interpreter runtimes (`node`, `python`, and similar); the linter now rejects them.
- First npm release as `@egorlem/zsh-completion`.

## [1.2.0] - 2026-10-30

### Changed

- Scripts split by role: `scripts/collect/` for fact collection, `scripts/verify/` for lint, gate, and TAB checks, and `scripts/lib/` for shared helpers. `scripts/README.md` documents the layout.

## [1.1.1] - 2026-10-30

### Changed

- Help probing falls back to `cmd help <sub>`, `cmd <sub> help`, and man when `--help` is unusable. `=` is allowed only for long options the CLI accepts.

### Documentation

- Removed a duplicated completion skeleton from `SKILL.md` and described the skill's source and verification coverage.

## [1.1.0] - 2026-10-30

### Added

- `scripts/preflight.zsh` collects the active `fpath`, shadowed copies, and target candidates in one pass.
- `scripts/gate.zsh` checks whether the zpty TAB harness can run.

### Changed

- `SKILL.md` documents the preflight decision and the L1–L3 verification levels.

## [1.0.0] - 2026-10-29

### Added

- Initial release (as `gwz-zsh-completions`): native zsh completion workflow with templates, help parsing, zsh patterns, anti-patterns, lint, `fpath` discovery, safe help probing, a real-TAB harness through zpty, and the `_demo` fixture.
- `GWZCS-*` metadata header for generated completion files.
