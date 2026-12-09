# spec.zsh — одна строка таблицы -> одна zsh-спека.
#
# Чистые функции без I/O. Единственное место, где живёт синтаксис _arguments:
# escape для парсера спек и кавычки для шелла — разные вещи, применяются в
# обратном порядке.
#
#   lib_spec_esc <text>       экранирование для _arguments: \ [ ] :
#   lib_spec_quote <text>     одинарные кавычки для шелла
#   lib_spec_opt <names> <arity> <meta> <values> <desc> <attrs>
#   lib_spec_arg <names> <arity> <meta> <values> <attrs>

# '\'' — выйти из кавычек, экранированная кавычка, войти обратно
typeset -g __SPEC_SQ=$'\'\\\'\''

# lib_spec_esc <text>
lib_spec_esc() {
  local t=$1
  t=${t//\\/\\\\}
  t=${t//\[/\\[}
  t=${t//\]/\\]}
  t=${t//:/\\:}
  print -r -- "$t"
}

# lib_spec_esc_ws <text> — как esc, плюс пробел (для списка значений)
lib_spec_esc_ws() {
  local t=$(lib_spec_esc "$1")
  t=${t// /\\ }
  print -r -- "$t"
}

# lib_spec_quote <text> — текст в одинарных кавычках; кавычка внутри ломается
# на '\''. Порядок важен: esc применяется до quote, иначе удвоятся backslash'и.
lib_spec_quote() {
  local t=$1
  t=${t//\'/$__SPEC_SQ}
  print -r -- "'$t'"
}

# lib_spec_values <csv> — (v1 v2 v3), пусто если значений нет
lib_spec_values() {
  local values=$1
  [[ -z $values || $values == - ]] && return 0
  local -a vs=("${(@s:,:)values}")
  local -a out=()
  local v
  for v in "${(@)vs}"; do
    v=${v##[[:space:]]#}
    v=${v%%[[:space:]]#}
    [[ -n $v ]] && out+=("$(lib_spec_esc_ws "$v")")
  done
  (( ${#out} )) || return 0
  print -r -- "(${(j: :)out})"
}

# lib_spec_opt <names> <arity> <meta> <values> <desc> <attrs>
lib_spec_opt() {
  local names=$1 arity=$2 meta=$3 values=$4 desc=$5 attrs=$6
  local -a nm=("${(@s:,:)names}")
  local -a short=() long=()
  local n
  for n in "${(@)nm}"; do
    n=${n// /}
    [[ -z $n ]] && continue
    if [[ $n != --* && $n == -* ]]; then
      short+=($n)
    else
      long+=($n)
    fi
  done
  local -a ordered=("${(@)short}" "${(@)long}")
  (( ${#ordered} )) || return 1

  if [[ $desc == - ]]; then
    if [[ $meta != - && $arity != none ]]; then
      desc=$meta
    else
      desc=${(j:, :)ordered}
    fi
  fi
  [[ $attrs == *deprecated* ]] && desc="(deprecated) $desc"

  local tail=''
  if [[ $arity == req || $arity == opt ]]; then
    local m=$(lib_spec_esc "$meta")
    [[ $arity == opt ]] && tail="::$m:" || tail=":$m:"
    local vals=$(lib_spec_values "$values")
    [[ -n $vals ]] && tail="${tail}${vals}"
  fi

  local inner="[$(lib_spec_esc "$desc")]${tail}"
  local namepart
  local equals=0
  [[ $attrs == *equals* ]] && equals=1
  if (( ${#ordered} == 1 )); then
    namepart=$ordered[1]
    # '=' допустим только на длинной форме и без алиасов
    (( equals )) && [[ $namepart == --* ]] && namepart+='='
  else
    namepart="{"${(j:,:)ordered}"}"
  fi

  if [[ $attrs == *repeatable* ]]; then
    if (( ${#ordered} == 1 )); then
      lib_spec_quote "*${namepart}[$(lib_spec_esc "$desc")]${tail}"
      return 0
    fi
    print -r -- "'*'${namepart}$(lib_spec_quote "$inner")"
    return 0
  fi

  if (( ${#ordered} == 1 )); then
    lib_spec_quote "${namepart}[$(lib_spec_esc "$desc")]${tail}"
  else
    print -r -- "${namepart}$(lib_spec_quote "$inner")"
  fi
}

# lib_spec_arg <names> <arity> <meta> <values> <attrs>
lib_spec_arg() {
  local names=$1 arity=$2 meta=$3 values=$4 attrs=$5
  local m=$meta
  [[ $m == - ]] && m=${names// /}
  [[ -n $m ]] || return 1
  m=$(lib_spec_esc "$m")

  local prefix=':'
  [[ $arity == opt ]] && prefix='::'
  [[ $attrs == *repeatable* ]] && prefix="*${prefix}"

  local vals=$(lib_spec_values "$values")
  lib_spec_quote "${prefix}${m}:${vals}"
}
