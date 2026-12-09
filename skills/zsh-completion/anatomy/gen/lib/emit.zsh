# emit.zsh — форма файла: заголовок, диспетчеры, списки, листья.
#
# Забирает модель из table.zsh и спеки из spec.zsh, печатает текст в stdout.
# Файлов не пишет и ничего не проверяет: это делает gen.zsh.
#
#   lib_emit_all            весь файл
#   lib_emit_header         #compdef + блок GWZCS-*
#   lib_emit_node <path>    узел: диспетчер со списком детей или лист
#   lib_emit_dispatch <path>
#   lib_emit_commands <path>
#   lib_emit_leaf <path>
#   lib_emit_stub <path>

typeset -g PROGVER='unknown'
typeset -gi N_SPECS=0
typeset -ga NODE_SPECS=()

lib_fn() {
  local node=$1
  node=${node//./_}
  node=${node//-/_}
  print -r -- "_$node"
}

# lib_names <csv> — имена без пробелов, по строке на имя
lib_names() {
  local -a names=("${(@s:,:)1}")
  local n
  for n in "${(@)names}"; do
    n=${n// /}
    [[ -n $n ]] && print -r -- "$n"
  done
}

# lib_node_specs <path> — заполняет NODE_SPECS спеками узла в порядке source
lib_node_specs() {
  local node=$1 i
  local -a idx=()
  NODE_SPECS=()
  idx=("${(@f)$(lib_table_opts "$node")}")
  for i in "${(@)idx}"; do
    [[ -n $i ]] || continue
    [[ $R_ATTRS[i] == *hidden* ]] && continue
    NODE_SPECS+=("$(lib_spec_opt "$R_NAMES[i]" "$R_ARITY[i]" "$R_META[i]" "$R_VALUES[i]" "$R_DESC[i]" "$R_ATTRS[i]")")
    (( N_SPECS++ ))
  done
  idx=("${(@f)$(lib_table_args "$node")}")
  for i in "${(@)idx}"; do
    [[ -n $i ]] || continue
    [[ $R_ATTRS[i] == *hidden* ]] && continue
    NODE_SPECS+=("$(lib_spec_arg "$R_NAMES[i]" "$R_ARITY[i]" "$R_META[i]" "$R_VALUES[i]" "$R_ATTRS[i]")")
    (( N_SPECS++ ))
  done
}

lib_emit_header() {
  local -a names=("${(@f)$(lib_names "$NODES_NAMES[$ROOT]")}")
  print -r -- "#compdef ${(j: :)names}"
  print -r -- ''
  print -r -- '# GWZCS-Schema: 1'
  print -r -- "# GWZCS-Program: $names[1]"
  print -r -- "# GWZCS-Program-Version: $PROGVER"
  print -r -- '# GWZCS-Completion-Source: ai'
  print -r -- ''
}

lib_emit_dispatch() {
  local node=$1
  local fn=$(lib_fn "$node")
  lib_node_specs "$node"
  local -a specs=("${(@)NODE_SPECS}")
  local -a kids=("${(@f)$(lib_table_children "$node")}")
  local spec child x
  local -a words=() w=()

  print -r -- "${fn}() {"
  print -r -- '  local curcontext="$curcontext" state line'
  print -r -- '  typeset -A opt_args'
  print -r -- '  local ret=1'
  print -r -- ''
  print -r -- '  _arguments -s -S -C \'
  for spec in "${(@)specs}"; do
    [[ -n $spec ]] && print -r -- "    $spec \\"
  done
  print -r -- "    '(-): :->command' \\"
  print -r -- "    '(-)*:: :->args' && ret=0"
  print -r -- ''
  print -r -- '  case $state in'
  print -r -- '    (command)'
  print -r -- "      ${fn}_commands && ret=0"
  print -r -- '      ;;'
  print -r -- '    (args)'
  print -r -- '      case $words[1] in'
  for child in "${(@)kids}"; do
    [[ -n $child ]] || continue
    words=("${(@f)$(lib_names "$NODES_NAMES[$child]")}")
    print -r -- "        (${(j:|:)words}) $(lib_fn "$child") && ret=0 ;;"
  done
  print -r -- '        (*) _default && ret=0 ;;'
  print -r -- '      esac'
  print -r -- '      ;;'
  print -r -- '  esac'
  print -r -- ''
  print -r -- '  return ret'
  print -r -- '}'
  print -r -- ''
}

lib_emit_commands() {
  local node=$1
  local fn=$(lib_fn "$node")
  local label=${node//./ }
  local -a kids=("${(@f)$(lib_table_children "$node")}")
  local child x desc
  local -a names=()

  print -r -- "${fn}_commands() {"
  print -r -- '  local -a commands=('
  for child in "${(@)kids}"; do
    [[ -n $child ]] || continue
    desc=$NODES_DESC[$child]
    [[ $desc == - ]] && desc=''
    names=("${(@f)$(lib_names "$NODES_NAMES[$child]")}")
    for x in "${(@)names}"; do
      print -r -- "    $(lib_spec_quote "$x:$desc")"
    done
  done
  print -r -- '  )'
  print -r -- "  _describe -t commands '$label command' commands"
  print -r -- '}'
  print -r -- ''
}

lib_emit_leaf() {
  local node=$1
  local fn=$(lib_fn "$node")
  lib_node_specs "$node"
  local -a specs=("${(@)NODE_SPECS}")
  local -a real=()
  local spec
  local -i i last=0

  for spec in "${(@)specs}"; do
    [[ -n $spec ]] && real+=("$spec")
  done
  last=${#real}

  print -r -- "${fn}() {"
  print -r -- '  local curcontext="$curcontext" state line'
  print -r -- '  typeset -A opt_args'
  print -r -- '  local ret=1'
  print -r -- ''
  if (( last == 0 )); then
    print -r -- '  _default && ret=0'
  else
    print -r -- '  _arguments -s -S \'
    for (( i = 1; i <= last; i++ )); do
      if (( i == last )); then
        print -r -- "    $real[i] && ret=0"
      else
        print -r -- "    $real[i] \\"
      fi
    done
  fi
  print -r -- ''
  print -r -- '  return ret'
  print -r -- '}'
  print -r -- ''
}

lib_emit_stub() {
  local node=$1
  local fn=$(lib_fn "$node")
  print -r -- "${fn}() {"
  print -r -- "  # state=$NODES_STATE[$node]: факты не собраны, спеки не выдумываются"
  print -r -- '  return 1'
  print -r -- '}'
  print -r -- ''
}

lib_emit_node() {
  local node=$1
  local -a kids=("${(@f)$(lib_table_children "$node")}")
  local child
  local -i nc=0
  for child in "${(@)kids}"; do
    [[ -n $child ]] && (( nc++ ))
  done
  if (( nc )); then
    lib_emit_dispatch "$node"
    lib_emit_commands "$node"
    for child in "${(@)kids}"; do
      [[ -n $child ]] || continue
      lib_emit_node "$child"
    done
  elif [[ $NODES_STATE[$node] == done ]]; then
    lib_emit_leaf "$node"
  else
    lib_emit_stub "$node"
  fi
}

lib_emit_all() {
  lib_emit_header
  lib_emit_node "$ROOT"
}
