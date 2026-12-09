#!/usr/bin/env zsh
# check.zsh — гейт: проверить таблицу против контракта anatomy.md и против текста.
#
# Использование:
#   check.zsh [-t TABLE] [-m MERGED] <DIR> <команда>
#
#   TABLE   по умолчанию out/<команда>.anatomy.tsv
#   MERGED  по умолчанию DIR/merged.<команда>.txt
#
# Что проверяет (механика, без суждений):
#   1. ровно 11 колонок и точная шапка;
#   2. словари: kind, arity, attrs, state;
#   3. state есть только у cmd; у cmd он из done|pending|skipped|failed;
#   4. attrs: нет global, нет базового multi; alias_of:<path>;
#   5. meta без скобок < > [ ]; values без скобок;
#   6. если values есть, arity не none;
#   7. source = файл:строка: файл совпадает с merged, строка существует;
#   8. в цитируемой строке есть имя/meta из факта;
#   9. строки из блоков с rc!=0 допустимы только для cmd со state=failed,
#      и у такого узла не должно быть opt/arg-строк;
#  10. нет дублей path+kind+names;
#  11. у cmd path = родитель.имя: последний компонент совпадает с первым именем;
#  12. покрытие: каждый ##### node: из merged есть в таблице как cmd, и наоборот.
#
# Коды возврата:
#   0  замечаний нет
#   1  есть замечания (печатаются)
#   2  ошибка использования или нет файлов

emulate -L zsh
setopt extendedglob

typeset -g SCRIPT_NAME=${0:t}
source "${0:A:h}/lib/anatomy.zsh"

typeset -g  DIR='' CMD='' TABLE='' MERGED=''
typeset -ga MLINES=()          # строки merged
typeset -gA RC=()             # номер строки -> rc блока
typeset -gA NODE_AT=()        # узел из "##### node: X" -> номер строки
typeset -ga ROWS=()           # строки таблицы (без шапки)

typeset -gi PROBLEMS=0
typeset -ga REPORT=()
typeset -gi N_CMD=0 N_OPT=0 N_ARG=0

HEADER=$'path\tkind\tnames\tarity\tmeta\tvalues\tdesc\tsection\tsource\tattrs\tstate'
ATTRS_OK=(repeatable deprecated equals hidden)

__usage() {
  print -u2 "usage: $SCRIPT_NAME [-t TABLE] [-m MERGED] <DIR> <команда>"
  return 2
}

# --- замечания ------------------------------------------------------------

__problem() {
  (( PROBLEMS++ ))
  REPORT+=("$1")
}

# --- загрузка merged ------------------------------------------------------

__load_merged() {
  MLINES=("${(@f)$(<$MERGED)}")
  RC=()
  NODE_AT=()

  local line
  local -i i=0 cur_rc=0
  for line in "${(@)MLINES}"; do
    (( i++ ))
    if [[ $line == '===== block '* ]]; then
      cur_rc=$(lib_block_rc "$line")
      [[ $cur_rc == <-> || $cur_rc == -<-> ]] || cur_rc=0
      RC[$i]=$cur_rc
    else
      RC[$i]=$cur_rc
    fi

    if [[ $line == '##### node: '* ]]; then
      NODE_AT[${line#\#\#\#\#\# node: }]=$i
    fi
  done
}

# --- одна строка таблицы --------------------------------------------------

__check_row() {
  local -i n=$1
  local row=$2
  local -a f=()

  f=("${(@ps:\t:)row}")

  if (( ${#f} != 11 )); then
    __problem "строка $n: колонок ${#f}, нужно 11"
    return
  fi

  local path=$f[1] kind=$f[2] names=$f[3] arity=$f[4] meta=$f[5] values=$f[6] desc=$f[7] section=$f[8] source=$f[9] attrs=$f[10] state=$f[11]
  local tag="строка $n ($path $kind ${names})"

  # 2. словари
  [[ $kind == (cmd|opt|arg) ]] || __problem "$tag: kind=$kind"
  [[ $arity == (none|req|opt) || ( $kind == cmd && $arity == - ) ]] \
    || __problem "$tag: arity=$arity"

  case $kind in
    (cmd) (( N_CMD++ )) ;;
    (opt) (( N_OPT++ )) ;;
    (arg) (( N_ARG++ )) ;;
  esac

  # 3. state
  if [[ $kind == cmd ]]; then
    [[ $state == (done|pending|skipped|failed) ]] || __problem "$tag: state=$state"
  else
    [[ $state == - ]] || __problem "$tag: state=$state, у $kind должно быть -"
  fi

  # 4. attrs
  if [[ $attrs != - ]]; then
    local a
    for a in ${(s:,:)attrs}; do
      if [[ $a == alias_of:* ]]; then
        [[ -n ${a#alias_of:} ]] || __problem "$tag: пустой alias_of"
      elif (( ! ${ATTRS_OK[(I)$a]} )); then
        __problem "$tag: attrs=$a (global и multi не существуют; словарь: ${(j:, :)ATTRS_OK}, alias_of:<path>)"
      fi
    done
  fi

  # 5. скобки в meta и values
  [[ $meta == *[\[\]\<\>]* ]] && __problem "$tag: meta=$meta — без скобок"
  [[ $values == *[\[\]\<\>]* ]] && __problem "$tag: values=$values — без скобок"

  # 6. values без arity
  [[ $values != - && $arity == none ]] && __problem "$tag: values есть, а arity=none"

  # 7. source
  if [[ $source != *:* ]]; then
    __problem "$tag: source=$source — нужно файл:строка"
    return
  fi
  local sfile=${source%:*} sline=${source##*:}
  if [[ $sfile != ${MERGED:t} ]]; then
    __problem "$tag: source-файл $sfile, ожидался ${MERGED:t}"
  fi
  if [[ $sline != <-> ]]; then
    __problem "$tag: source-строка не число: $sline"
    return
  fi
  if (( sline < 1 || sline > ${#MLINES} )); then
    __problem "$tag: source-строки $sline нет в ${MERGED:t} (всего ${#MLINES})"
    return
  fi

  local text=$MLINES[sline]

  # 9. блок с rc!=0
  if (( ${RC[$sline]:-0} != 0 )); then
    if [[ $kind != cmd || $state != failed ]]; then
      __problem "$tag: source в блоке с rc=${RC[$sline]} — это ответ-ошибка, а не справка"
    fi
  fi

  # 8. имя/meta есть в цитируемой строке
  local -a toks=()
  local t found=0
  case $kind in
    (cmd)
      toks=(${${path##*.}})
      ;;
    (opt)
      toks=(${(s:,:)names})
      ;;
    (arg)
      [[ $meta != - ]] && toks=($meta)
      ;;
  esac

  for t in "${(@)toks}"; do
    t=${t##[[:space:]]#}
    t=${t%%[[:space:]]#}
    t=${t##-}
    [[ -z $t ]] && continue
    if [[ $text == *$t* ]]; then
      found=1
      break
    fi
  done

  if (( ${#toks} )) && (( ! found )); then
    __problem "$tag: в строке $sline нет ни одного из: ${(j:, :)toks}"
  fi

  ROWS+=($row)
}

# --- проверки по всей таблице --------------------------------------------

__check_table() {
  local -a rows=("${(@f)$(<$TABLE)}")
  local header=$rows[1]
  local -a body=("${(@)rows[2,-1]}")

  if [[ $header != $HEADER ]]; then
    __problem "шапка не совпадает с контрактом"
    __problem "  получено: $(print -r -- "$header" | tr '\t' '|')"
    __problem "  ожидалось: $(print -r -- "$HEADER" | tr '\t' '|')"
    return
  fi

  local row
  local -i n=0
  for row in "${(@)body}"; do
    (( n++ ))
    [[ -z ${row//[[:space:]]/} ]] && continue
    __check_row $(( n + 1 )) "$row"
  done
}

__check_dups() {
  local row
  local -A seen=()
  local key
  for row in "${(@)ROWS}"; do
    local -a f=("${(@ps:\t:)row}")
    key="$f[1]|$f[2]|$f[3]"
    if [[ -n ${seen[$key]:-} ]]; then
      __problem "дубль: $f[1] $f[2] $f[3]"
    fi
    seen[$key]=1
  done
}

__check_paths() {
  local row path names name
  for row in "${(@)ROWS}"; do
    local -a f=("${(@ps:\t:)row}")
    [[ $f[2] == cmd ]] || continue
    path=$f[1]
    names=$f[3]
    name=${names%%,*}
    name=${name##[[:space:]]#}
    name=${name%%[[:space:]]#}
    if [[ ${path##*.} != $name ]]; then
      __problem "cmd $path: последний компонент пути не совпадает с первым именем ($name)"
    fi
  done
}

__check_coverage() {
  local row path
  local -A in_table=()
  local -A failed_node=()

  for row in "${(@)ROWS}"; do
    local -a f=("${(@ps:\t:)row}")
    [[ $f[2] == cmd ]] || continue
    in_table[$f[1]]=1
    [[ $f[11] == failed ]] && failed_node[$f[1]]=1
  done

  # каждый узел из merged — есть в таблице
  local node
  for node in "${(@k)NODE_AT}"; do
    (( ${+in_table[$node]} )) || __problem "узел из merged не попал в таблицу: $node"
  done

  # каждый узел таблицы — есть в merged
  for node in "${(@k)in_table}"; do
    (( ${+NODE_AT[$node]} )) || __problem "узел таблицы отсутствует в merged: $node"
  done

  # у failed-узла не должно быть opt/arg-строк с его path
  local f_path f_kind
  for row in "${(@)ROWS}"; do
    local -a f=("${(@ps:\t:)row}")
    f_path=$f[1]; f_kind=$f[2]
    if (( ${+failed_node[$f_path]} )) && [[ $f_kind == (opt|arg) ]]; then
      __problem "узел $f_path помечен failed, но у него есть строка $f_kind ($f[3])"
    fi
  done
}

# --- main -----------------------------------------------------------------

__main() {
  while (( $# )); do
    case $1 in
      (-h|--help) __usage; return 0 ;;
      (-t) shift; (( $# )) || { __usage; return 2 }; TABLE=$1; shift ;;
      (-m) shift; (( $# )) || { __usage; return 2 }; MERGED=$1; shift ;;
      (--) shift; break ;;
      (-*) print -u2 "неизвестная опция: $1"; return 2 ;;
      (*) break ;;
    esac
  done

  (( $# == 2 )) || { __usage; return 2 }
  DIR=$1
  CMD=$2

  [[ -n $TABLE ]]  || TABLE="out/$CMD.anatomy.tsv"
  [[ -n $MERGED ]] || MERGED="$DIR/merged.$CMD.txt"

  [[ -f $TABLE ]]  || { print -u2 "нет таблицы: $TABLE"; return 2 }
  [[ -f $MERGED ]] || { print -u2 "нет merged: $MERGED"; return 2 }

  __load_merged
  __check_table

  if (( ${#ROWS} )); then
    __check_dups
    __check_paths
    __check_coverage
  fi

  print -r -- "table:  $TABLE"
  print -r -- "merged: $MERGED (строк: ${#MLINES})"
  print -r -- "rows:   ${#ROWS} (cmd $N_CMD, opt $N_OPT, arg $N_ARG)"
  print -r -- "nodes:  ${#NODE_AT} в merged"

  if (( PROBLEMS )); then
    print -r -- ''
    print -r -- "замечаний: $PROBLEMS"
    print -rl -- "${(@)REPORT[1,60]}"
    (( PROBLEMS > 60 )) && print -r -- "  ... и ещё $(( PROBLEMS - 60 ))"
    print -r -- ''
    print -r -- 'result: FAIL'
    return 1
  fi

  print -r -- ''
  print -r -- 'result: OK'
  return 0
}

__main "$@"
