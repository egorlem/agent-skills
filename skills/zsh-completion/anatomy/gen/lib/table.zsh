# table.zsh — таблица anatomy: чтение, модель, проверки, порядок.
#
# Отвечает за вход генератора. На выход даёт строки и индексы, а не zsh-код.
#
#   lib_table_load <file>       tsv -> R_* ; 2 нет файла, 3 контракт
#   lib_table_index             R_* -> NODES_* / NODE_OPTS / NODE_ARGS / ROOT
#   lib_table_validate          жёсткие проверки; ERRORS, WARNINGS, STUBS
#   lib_table_opts <path>       индексы opt-строк узла, по source
#   lib_table_args <path>       индексы arg-строк узла, по source
#   lib_table_children <path>   пути детей, по source
#
# Секция ("Options for add:") не разбирается: это свободный текст. Привязка
# факта к узлу — только через path.

typeset -g HEADER=$'path\tkind\tnames\tarity\tmeta\tvalues\tdesc\tsection\tsource\tattrs\tstate'

typeset -ga R_PATH=() R_KIND=() R_NAMES=() R_ARITY=() R_META=() R_VALUES=()
typeset -ga R_DESC=() R_SECTION=() R_SOURCE=() R_ATTRS=() R_STATE=()

typeset -gA NODES_NAMES=() NODES_DESC=() NODES_STATE=() NODES_SOURCE=()
typeset -gA NODE_OPTS=() NODE_ARGS=() CHILDREN=()
typeset -ga NODE_PATHS=()
typeset -g ROOT=''

typeset -ga ERRORS=() WARNINGS=() STUBS=()

# --- чтение ---------------------------------------------------------------

lib_table_load() {
  local file=$1
  [[ -f $file ]] || { print -u2 "нет таблицы: $file"; return 2 }

  local -a lines=("${(@f)$(<$file)}")
  if [[ ${lines[1]} != $HEADER ]]; then
    print -u2 "шапка не по контракту: $file"
    return 3
  fi

  local row i
  local -a f=()
  local -i n=0
  for row in "${(@)lines[2,-1]}"; do
    (( n++ ))
    [[ -z ${row//[[:space:]]/} ]] && continue
    f=("${(@ps:\t:)row}")
    if (( ${#f} != 11 )); then
      print -u2 "строка $(( n + 1 )): колонок ${#f}, нужно 11"
      return 3
    fi
    R_PATH+=("$f[1]");   R_KIND+=("$f[2]");   R_NAMES+=("$f[3]")
    R_ARITY+=("$f[4]");  R_META+=("$f[5]");   R_VALUES+=("$f[6]")
    R_DESC+=("$f[7]");   R_SECTION+=("$f[8]"); R_SOURCE+=("$f[9]")
    R_ATTRS+=("$f[10]"); R_STATE+=("$f[11]")
  done
  (( ${#R_PATH} )) || { print -u2 "таблица пуста: $file"; return 3 }
  return 0
}

# --- модель ---------------------------------------------------------------

lib_table_index() {
  local -i i
  local node kind parent
  for (( i = 1; i <= ${#R_PATH}; i++ )); do
    node=$R_PATH[i] kind=$R_KIND[i]
    [[ -z $node ]] && { ERRORS+=("строка $i: пустой path"); continue }
    case $kind in
      (cmd)
        NODES_NAMES[$node]=$R_NAMES[i]
        NODES_DESC[$node]=$R_DESC[i]
        NODES_STATE[$node]=$R_STATE[i]
        NODES_SOURCE[$node]=${R_SOURCE[i]##*:}
        if [[ $node != *.* ]]; then
          if [[ -n $ROOT ]]; then
            ERRORS+=("вторая корневая cmd-строка: $node (уже $ROOT)")
          fi
          ROOT=$node
        else
          parent=${node%.*}
          CHILDREN[$parent]+="$node"$'\n'
        fi
        NODE_PATHS+=("$node")
        ;;
      (opt) NODE_OPTS[$node]+="$i"$'\n' ;;
      (arg) NODE_ARGS[$node]+="$i"$'\n' ;;
      (*) ERRORS+=("строка $i: kind=$kind") ;;
    esac
  done

  [[ -n $ROOT ]] || ERRORS+=("нет корневой cmd-строки")
  return 0
}

# --- проверки -------------------------------------------------------------

# короткие имена опций строки
lib_table_shorts() {
  local names=$1
  local -a nm=("${(@s:,:)names}")
  local n
  for n in "${(@)nm}"; do
    n=${n// /}
    [[ ${#n} == 2 && $n == -* ]] && print -r -- "$n"
  done
}

lib_table_validate() {
  local node i child
  local -a idx=()
  local -A known=()

  for node in "${(@)NODE_PATHS}"; do
    known[$node]=1
  done

  # число непустых элементов
  lib_count() {
    local -i c=0
    local x
    for x in "${(@)@}"; do
      [[ -n $x ]] && (( c++ ))
    done
    print -r -- $c
  }

  # V2: родитель каждой cmd-строки существует
  for node in "${(@)NODE_PATHS}"; do
    [[ $node == *.* ]] || continue
    child=${node%.*}
    (( ${+known[$child]} )) || ERRORS+=("$node: нет родительского узла $child")
  done

  # факты не на несуществующем узле
  for node in "${(@k)NODE_OPTS}" "${(@k)NODE_ARGS}"; do
    (( ${+known[$node]} )) || ERRORS+=("$node: opt/arg на неизвестном узле")
  done

  for node in "${(@)NODE_PATHS}"; do
    local -a opts=("${(@f)NODE_OPTS[$node]}")
    local -a args=("${(@f)NODE_ARGS[$node]}")
    local -a kids=("${(@f)CHILDREN[$node]}")

    # V1: не-корневой узел с детьми не владеет опциями/аргументами
    if [[ $node != $ROOT ]] && (( $(lib_count "${(@)kids}") )) && (( $(lib_count "${(@)opts}") + $(lib_count "${(@)args}") )); then
      local msg="$node: опции/аргументы на узле с детьми — проверь, не приписаны ли они детям"
      if (( STRICT )); then ERRORS+=("$msg") else WARNINGS+=("$msg") fi
    fi

    # V3/V8: общие короткие имена и полные дубли внутри узла
    local -A seen_short=() seen_names=()
    for i in "${(@)opts}"; do
      [[ -n $i ]] || continue
      local -a sh=("${(@f)$(lib_table_shorts "$R_NAMES[i]")}")
      local s=''
      for s in "${(@)sh}"; do
        [[ -n $s ]] || continue
        if (( ${+seen_short[$s]} )); then
          ERRORS+=("$node: короткое имя $s у двух опций ($R_NAMES[$seen_short[$s]] и $R_NAMES[$i])")
        fi
        seen_short[$s]=$i
      done
      if (( ${+seen_names[$R_NAMES[i]]} )); then
        ERRORS+=("$node: дубль опции $R_NAMES[i]")
      fi
      seen_names[$R_NAMES[i]]=$i

      # V5: значение обязательно, но имени значения нет
      if [[ $R_ARITY[i] == (req|opt) && $R_META[i] == - ]]; then
        ERRORS+=("$node: $R_NAMES[i] arity=$R_ARITY[i], но meta=- — спек не собрать")
      fi
      # V7: скобки в значениях ломают (...)
      if [[ $R_VALUES[i] == *'['* || $R_VALUES[i] == *']'* || \
            $R_VALUES[i] == *'('* || $R_VALUES[i] == *')'* ]]; then
        ERRORS+=("$node: $R_NAMES[i] values содержат скобки: $R_VALUES[i]")
      fi
    done

    # V4: обязательный аргумент после необязательного/повторяемого
    local seen_soft=0
    for i in "${(@)args}"; do
      [[ -n $i ]] || continue
      if [[ $R_ARITY[i] == opt || $R_ATTRS[i] == *repeatable* ]]; then
        seen_soft=1
      elif (( seen_soft )) && [[ $R_ARITY[i] == req ]]; then
        ERRORS+=("$node: обязательный аргумент $R_NAMES[i] после необязательного")
      fi
      [[ $R_META[i] == - && $R_NAMES[i] == - ]] && ERRORS+=("$node: arg без meta и names")
    done

    # V6: незавершённый узел -> заглушка
    if [[ $NODES_STATE[$node] != done ]]; then
      STUBS+=("$node")
      local msg="$node: state=$NODES_STATE[$node], будет заглушка"
      if (( STRICT )); then ERRORS+=("$msg") else WARNINGS+=("$msg") fi
    fi
  done
  return 0
}

# --- порядок --------------------------------------------------------------

# lib_table_sort_rows <newline idx> — по номеру строки source, затем по порядку
lib_table_sort_rows() {
  local raw=$1
  [[ -z ${raw//[[:space:]]/} ]] && return 0
  local -a idx=("${(@f)raw}")
  local i line out=''
  for i in "${(@)idx}"; do
    [[ -n $i ]] || continue
    line=${R_SOURCE[i]##*:}
    out+="$line"$'\t'"$i"$'\n'
  done
  print -r -- "${out%$'\n'}" | LC_ALL=C sort -t $'\t' -k1,1n -k2,2n | cut -f2
}

lib_table_opts() {
  lib_table_sort_rows "${NODE_OPTS[$1]:-}"
}

lib_table_args() {
  lib_table_sort_rows "${NODE_ARGS[$1]:-}"
}

lib_table_children() {
  local node=$1
  local raw=${CHILDREN[$node]:-}
  [[ -z ${raw//[[:space:]]/} ]] && return 0
  local -a kids=("${(@f)raw}")
  local child out=''
  for child in "${(@)kids}"; do
    [[ -n $child ]] || continue
    out+="${NODES_SOURCE[$child]:-0}"$'\t'"$child"$'\n'
  done
  print -r -- "${out%$'\n'}" | LC_ALL=C sort -t $'\t' -k1,1n -k2,2n | cut -f2
}
