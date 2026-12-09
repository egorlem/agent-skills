#!/usr/bin/env zsh
# Verify the Cursor multi-plugin layout: `.cursor-plugin/marketplace.json` at the
# repository root and one Cursor plugin per skill under `skills/`.
#
# Usage: scripts/verify-plugin.zsh
# Exit status: 0 when every check passes, 1 otherwise.

emulate -L zsh
setopt null_glob pipe_fail extended_glob

root=${0:A:h:h}
cd -- "$root" || exit 1

fail=0
pass() { print -r -- "ok    $*" }
warn() { print -r -- "warn  $*" }
bad() { print -r -- "FAIL  $*"; fail=1 }

kebab='^[a-z0-9]([-a-z0-9.]*[a-z0-9])?$'
contains_dotdot='(^|/)\.\.(/|$)'

# Frontmatter of a SKILL.md as "key: value" lines, or empty when it has none.
frontmatter() {
  awk 'NR == 1 && $0 != "---" { exit }
       NR > 1 && $0 == "---" { exit }
       NR > 1 { print }' "$1"
}

# A kebab-case identifier: lowercase, alphanumerics, hyphens, and periods, no
# doubled separators, no leading or trailing separator.
is_kebab() {
  [[ $1 =~ $kebab && $1 != *--* && $1 != *..* ]]
}

# --- marketplace ----------------------------------------------------------

marketplace=.cursor-plugin/marketplace.json
if [[ ! -f $marketplace ]]; then
  bad "$marketplace is missing"
  exit 1
fi

if ! jq empty -- "$marketplace" 2>/dev/null; then
  bad "$marketplace is not valid JSON"
  exit 1
fi
pass "$marketplace is valid JSON"

if [[ -e plugin.json ]]; then
  bad "a root plugin.json turns the whole repository into one plugin; list skills in $marketplace instead"
fi

market_name=$(jq -r '.name // empty' -- "$marketplace")
if is_kebab "$market_name"; then
  pass "marketplace name: $market_name"
else
  bad "marketplace name is not kebab-case: ${market_name:-missing}"
fi

owner=$(jq -r '.owner.name // empty' -- "$marketplace")
[[ -n $owner ]] && pass "marketplace owner: $owner" || bad "marketplace owner.name is missing"

plugin_count=$(jq -r '.plugins | if type == "array" then length else -1 end' -- "$marketplace")
if (( plugin_count > 0 )); then
  pass "marketplace lists $plugin_count plugin(s)"
else
  bad "marketplace plugins must be a non-empty array"
  exit 1
fi

# --- listed plugins -------------------------------------------------------

typeset -A listed
typeset -a rows
rows=("${(@f)$(jq -r '.plugins[] | [.name // "", .source // ""] | @tsv' -- "$marketplace")}")

for row in $rows; do
  pname=${row%%$'\t'*}
  source=${row#*$'\t'}

  if is_kebab "$pname"; then
    pass "plugin entry: $pname"
  else
    bad "plugin entry name is not kebab-case: ${pname:-missing}"
    continue
  fi

  if (( ${+listed[$pname]} )); then
    bad "duplicate plugin entry: $pname"
    continue
  fi
  listed[$pname]=1

  if [[ -z $source ]]; then
    bad "$pname: source is missing"
    continue
  fi
  if [[ $source == /* || $source =~ $contains_dotdot ]]; then
    bad "$pname: source must be a relative path without '..': $source"
    continue
  fi
  if [[ ! -d $source ]]; then
    bad "$pname: source directory does not exist: $source"
    continue
  fi

  manifest=$source/.cursor-plugin/plugin.json
  if [[ ! -f $manifest ]]; then
    bad "$pname: missing $manifest"
    continue
  fi
  if ! jq empty -- "$manifest" 2>/dev/null; then
    bad "$pname: $manifest is not valid JSON"
    continue
  fi
  pass "$pname: $manifest"

  mname=$(jq -r '.name // empty' -- "$manifest")
  if [[ $mname == $pname ]]; then
    pass "$pname: manifest name matches the marketplace entry"
  else
    bad "$pname: manifest name '${mname:-missing}' does not match the entry"
  fi

  # Cursor treats a SKILL.md at the plugin root as a single-skill plugin, as
  # long as the manifest declares no skills paths and there is no skills/ dir.
  has_skills_field=$(jq -r 'if (.skills // null) == null then "no" else "yes" end' -- "$manifest")
  skill_file=$source/SKILL.md
  if [[ $has_skills_field == no && ! -d $source/skills ]]; then
    if [[ ! -f $skill_file ]]; then
      bad "$pname: no SKILL.md at the plugin root"
      continue
    fi
    pass "$pname: root SKILL.md (single-skill plugin)"

    front=$(frontmatter "$skill_file")
    sname=$(print -r -- "$front" | sed -n 's/^name:[[:space:]]*//p' | head -n 1 | tr -d "\"'")
    sdesc=$(print -r -- "$front" | sed -n 's/^description:[[:space:]]*//p' | head -n 1)
    if [[ $sname == $pname ]]; then
      pass "$pname: frontmatter name"
    else
      bad "$pname: frontmatter name '${sname:-missing}' does not match the plugin name"
    fi
    if (( ${#sdesc} > 0 && ${#sdesc} <= 1024 )); then
      pass "$pname: description ${#sdesc} chars"
    else
      bad "$pname: description must be 1..1024 chars, got ${#sdesc}"
    fi
  else
    warn "$pname: components are declared by paths; root SKILL.md checks skipped"
  fi

  pkg=$source/package.json
  if [[ -f $pkg ]]; then
    manifest_version=$(jq -r '.version // empty' -- "$manifest")
    pkg_version=$(jq -r '.version // empty' -- "$pkg")
    if [[ -n $manifest_version && $manifest_version == $pkg_version ]]; then
      pass "$pname: version $pkg_version matches package.json"
    else
      bad "$pname: manifest version ${manifest_version:-missing} != package.json version ${pkg_version:-missing}"
    fi
  fi
done

# --- unlisted skills ------------------------------------------------------

for dir in skills/*(/N); do
  [[ -f $dir/SKILL.md ]] || continue
  skill=${dir:t}
  (( ${+listed[$skill]} )) && continue
  bad "skills/$skill has a SKILL.md but no marketplace entry"
done

# --- result ---------------------------------------------------------------

if (( fail )); then
  print -r -- "plugin verification failed"
  exit 1
fi
print -r -- "plugin verification passed"
