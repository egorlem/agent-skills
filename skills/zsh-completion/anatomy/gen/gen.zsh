#!/usr/bin/env zsh
# gen.zsh — вход генератора: аргументы, гейт, порядок шагов, запись файла.
#
# Вход:  out/<команда>.anatomy.tsv   (артефакт этапа anatomy)
# Выход: _<команда>                  (native zsh completion)
#
# Единственный вход — таблица. Текст справки, merged-файлы и check.zsh генератор
# не читает и не вызывает: сверка таблицы с текстом — этап anatomy, его гейт
# должен быть зелёным до запуска. Здесь проверяется только то, без чего нельзя
# собрать спек (lib/table.zsh, V1–V8).
#
# Запись атомарная: _cmd.tmp, затем mv.
#
# Использование:
#   gen.zsh [-o OUT] [--program-version V] [--strict] <TABLE>
#
#   TABLE   путь к таблице; имя программы берётся из её корневой cmd-строки
#   -o OUT  куда писать (по умолчанию рядом с таблицей: _<программа>)
#   --program-version  значение GWZCS-Program-Version (по умолчанию unknown)
#   --strict           незавершённые узлы и опции на узле с детьми — ошибка
#   -h                 эта справка
#
# Коды возврата:
#   0  файл собран
#   1  собрано с предупреждениями
#   2  ошибка использования, нет входных файлов
#   3  контракт таблицы не прошёл
#
# Модули:
#   lib/table.zsh  строки, модель, проверки, порядок
#   lib/spec.zsh   строка -> спек
#   lib/emit.zsh   текст файла

emulate -L zsh
setopt extendedglob

typeset -g SCRIPT_NAME=${0:t}
typeset -g SCRIPT_DIR=${0:A:h}
source "$SCRIPT_DIR/lib/spec.zsh"
source "$SCRIPT_DIR/lib/table.zsh"
source "$SCRIPT_DIR/lib/emit.zsh"

typeset -g TABLE='' MERGED='' OUT='' CMD=''
typeset -gi STRICT=0

__usage() {
  print -u2 "usage: $SCRIPT_NAME [-o OUT] [--program-version V] [--strict] <TABLE>"
  return 2
}

__report() {
  local w k
  local -i no=0 na=0
  for k in "${(@)R_KIND}"; do
    case $k in
      (opt) (( no++ )) ;;
      (arg) (( na++ )) ;;
    esac
  done
  print -r -- "table:   $TABLE"
  print -r -- "out:     $OUT"
  print -r -- "rows:    ${#R_PATH} (cmd ${#NODE_PATHS}, opt $no, arg $na)"
  print -r -- "specs:   $N_SPECS"
  for w in "${(@)WARNINGS}"; do
    print -r -- "warn:    $w"
  done
  if (( ${#WARNINGS} )); then
    print -r -- 'result:  OK (с предупреждениями)'
  else
    print -r -- 'result:  OK'
  fi
}

__main() {
  local -a args=()
  while (( $# )); do
    case $1 in
      (-h|--help) __usage; return 0 ;;
      (-o) shift; (( $# )) || return 2; OUT=$1; shift ;;
      (-o?*) OUT=${1#-o}; shift ;;
      (--program-version) shift; (( $# )) || return 2; PROGVER=${1#v}; shift ;;
      (--program-version=*) PROGVER=${1#*=}; PROGVER=${PROGVER#v}; shift ;;
      (--strict) STRICT=1; shift ;;
      (--) shift; args+=("${(@)@}"); break ;;
      (-*) print -u2 "неизвестная опция: $1"; return 2 ;;
      (*) args+=("$1"); shift ;;
    esac
  done

  (( ${#args} == 1 )) || { __usage; return 2 }
  TABLE=$args[1]
  [[ -n $PROGVER ]] || PROGVER=unknown

  lib_table_load "$TABLE" || return

  lib_table_index
  lib_table_validate

  [[ -n $OUT ]] || OUT="${TABLE:h}/_${${NODES_NAMES[$ROOT]}%%,*}"
  # -o с каталогом на конце — дописать имя файла
  [[ $OUT == */ ]] && OUT="${OUT}_${${NODES_NAMES[$ROOT]}%%,*}"

  if (( ${#ERRORS} )); then
    local e
    for e in "${(@)ERRORS}"; do
      print -u2 "error: $e"
    done
    print -u2 "$SCRIPT_NAME: таблица не годится для генерации"
    return 3
  fi

  mkdir -p -- "${OUT:h}" || { print -u2 "$SCRIPT_NAME: не создать каталог ${OUT:h}"; return 2 }
  local tmp="$OUT.tmp"
  if ! lib_emit_all > "$tmp"; then
    rm -f -- "$tmp"
    print -u2 "$SCRIPT_NAME: эмит упал"
    return 3
  fi
  mv -- "$tmp" "$OUT"

  __report
  (( ${#WARNINGS} )) && return 1
  return 0
}

__main "$@"
exit $?
