#!/usr/bin/env zsh
# probe.zsh — шаг 1: один файл с ответом команды и шапкой, откуда он взят.
#
# Контракт (никаких решений о содержимом):
#   вход:  <команда> [аргументы...]
#   выход: DIR/help.txt — единственный файл:
#            # техническая шапка: все попытки, коды, размеры, источники
#            # ---
#            <текст ответа, который оставлен>
#
# Внутри файла — ВСЕ РАЗЛИЧНЫЕ ответы на четыре флага, склеенные в один файл.
# Каждый блок начинается со строки-разделителя: код возврата, размеры потоков
# и источники. Дубли схлопнуты: если `pi --help` и `pi -h` отдали байт-в-байт
# одно и то же, блок один, а источников в нём два.
#
# Скрипт НЕ выбирает, какой ответ главный, не решает, где справка, не
# разбирает заголовки и не строит дерево. Выбор — этап модели.
#
# Почему без выбора: длина не показатель. У colima настоящая справка —
# `--help` (1152 байта, rc=0, stdout), а `--help-all` отдаёт ошибку
# `unknown flag` вместе с полным usage (1196 байт, rc=1, stderr). Правило
# «самый большой ответ» выбрало бы ошибку.
#
# Использование:
#   probe.zsh [-o DIR] [-t SEC] [-f ФЛАГ]... <команда> [аргументы...]
#
# Опции:
#   -o DIR     куда писать (по умолчанию ./help-probe/<команда>)
#   -t SEC     таймаут одной попытки (по умолчанию 3)
#   -f ФЛАГ    какой флаг пробовать, можно повторять; без -f — четыре:
#              --help -h --help-all --usage
#   --cwd DIR  где запускать команду (по умолчанию — пустой временный каталог)
#   -h         эта справка
#
# Рабочий каталог: команда запускается в пустом временном каталоге, чтобы её
# вывод не зависел от того, откуда запустили probe. Иначе `ls -h` перечисляет
# файлы репозитория, артефакт получается невоспроизводимым, а незнакомая
# команда с побочным эффектом работает прямо в проекте. Если команде нужен
# контекст проекта — `--cwd DIR` или `--cwd .`.
#
# Маркер дерева: если DIR — это каталог узла внутри дерева (DIR/../flag), и там
# записан другой флаг, probe предупреждает в stderr. Он не отказывается работать
# и не переписывает маркер: решение о флаге принимается на этом шаге.
#
# Почему только флаги: словесные формы (`help`, `cmd help <sub>`) — это
# подкоманды, а не флаг. Они могут выполнить команду: у `pi` слово `help`
# уходит в модель как запрос, у `ls` ключ `-h` печатает список файлов.
#
# Коды возврата:
#   0  файл собран
#   2  ошибка использования
#   3  команда не найдена

emulate -L zsh
setopt extendedglob

typeset -g SCRIPT_NAME=${0:t}

# ---------------------------------------------------------------------------
# Состояние
# ---------------------------------------------------------------------------
# Глобальное намеренно: функции ниже меняют срезы состояния и ничего не
# возвращают структурами, чтобы не тащить массивы через return.

typeset -g  OPT_DIR=''                    # -o
typeset -gi OPT_LIMIT=3                   # -t
typeset -ga OPT_FLAGS=(--help -h --help-all --usage)
typeset -ga OPT_USER_FLAGS=()             # -f (может повторяться)

typeset -ga BASE=()                       # команда и аргументы
typeset -g  OUTDIR=''                     # куда писать
typeset -g  WORKDIR=''                    # временный каталог
typeset -g  ARTIFACT=''                   # путь help.txt
typeset -g  OPT_CWD=''                    # --cwd
typeset -g  RUNCWD=''                     # где реально запускаем команду

typeset -ga ROWS=()                       # "cmd<TAB>rc<TAB>out<TAB>err<TAB>hash<TAB>body"
typeset -ga GROUPS=()                     # "sources<TAB>rc<TAB>out<TAB>err<TAB>body"
typeset -gA GROUP_INDEX=()                # hash -> номер группы (1-based)

# ---------------------------------------------------------------------------
# Мелкие помощники
# ---------------------------------------------------------------------------

__usage() {
  print -u2 "usage: $SCRIPT_NAME [-o DIR] [-t SEC] [-f ФЛАГ]... [--cwd DIR] <команда> [аргументы...]"
  return 2
}

# Разбор аргументов. Ошибка — код 2; заполняет OPT_* и BASE.
__parse_args() {
  while (( $# )); do
    case $1 in
      (-h|--help) __usage; return 1 ;;
      (-o) shift; (( $# )) || { __usage; return 1 }; OPT_DIR=$1; shift ;;
      (-t) shift; (( $# )) || { __usage; return 1 }; OPT_LIMIT=$1; shift ;;
      (-f) shift; (( $# )) || { __usage; return 1 }; OPT_USER_FLAGS+=($1); shift ;;
      (--cwd) shift; (( $# )) || { __usage; return 1 }; OPT_CWD=$1; shift ;;
      (--) shift; break ;;
      (-*) print -u2 "неизвестная опция: $1"; return 1 ;;
      (*) break ;;
    esac
  done

  (( $# )) || { __usage; return 1 }

  (( ${#OPT_USER_FLAGS} )) && OPT_FLAGS=("${(@)OPT_USER_FLAGS}")
  BASE=("$@")
  return 0
}

# Есть ли команда в PATH. 0 — есть, 3 — нет.
__check_command() {
  if (( ! $+commands[$BASE[1]] )); then
    print -u2 "команда не найдена: $BASE[1]"
    return 3
  fi
  return 0
}

__prepare_outdir() {
  OUTDIR=$OPT_DIR
  [[ -n $OUTDIR ]] || OUTDIR="./help-probe/${BASE[1]:t}"
  mkdir -p -- $OUTDIR || { print -u2 "не удалось создать: $OUTDIR"; return 2 }
  WORKDIR=$(mktemp -d "${TMPDIR:-/tmp}/probe.XXXXXX") || return 2

  # Рабочий каталог для запуска: пустой по умолчанию, либо заданный через --cwd.
  if [[ -n $OPT_CWD ]]; then
    RUNCWD=${OPT_CWD:A}
    [[ -d $RUNCWD ]] || { print -u2 "нет каталога для --cwd: $OPT_CWD"; return 2 }
  else
    RUNCWD=$WORKDIR/cwd
    mkdir -p -- $RUNCWD || return 2
  fi
  ARTIFACT="$OUTDIR/help.txt"
  return 0
}

# ---------------------------------------------------------------------------
# Запуск
# ---------------------------------------------------------------------------

# Запуск с ограничением по времени: timeout/gtimeout в macOS нет, поэтому
# сторожевой процесс усыпляем на OPT_LIMIT и убиваем цель, если не ответила.
__run() {
  local outf=$1 errf=$2
  shift 2

  ( cd -- "$RUNCWD" 2>/dev/null || exit 1
    export LC_ALL=C LANG=C NO_COLOR=1 TERM=dumb COLUMNS=200
    export PAGER=cat GIT_PAGER=cat MANPAGER=cat
    exec "$@" ) >$outf 2>$errf &
  local pid=$!
  ( sleep $OPT_LIMIT; kill -TERM $pid 2>/dev/null ) &
  local watchdog=$!

  wait $pid
  local -i rc=$?

  kill -TERM $watchdog 2>/dev/null
  wait $watchdog 2>/dev/null

  return $rc
}

# Механическая чистка: overstrike man-страниц, CR, BEL, ANSI.
__clean() {
  local f=$1 text
  text=$(<$f)
  if [[ $text == *$'\b'* ]] && (( $+commands[col] )); then
    print -rn -- "$text" | col -bx > $f
  else
    text=${text//$'\b'/}
    text=${text//$'\r'/}
    text=${text//$'\a'/}
    text=${text//$'\e'\[[0-9;?]#[A-Za-z~]/}
    print -rn -- "$text" > $f
  fi
}

__hash_of() {
  local f=$1
  if (( $+commands[shasum] )); then
    shasum -a 256 < $f | cut -d' ' -f1
  elif (( $+commands[sha256sum] )); then
    sha256sum < $f | cut -d' ' -f1
  else
    print -r -- '-'
  fi
}

# ---------------------------------------------------------------------------
# Сбор: все флаги, каждая попытка — строка в ROWS
# ---------------------------------------------------------------------------

__collect() {
  local flag outf errf body h
  local -i i=0 rc out_bytes err_bytes

  for flag in $OPT_FLAGS; do
    (( i++ ))
    outf=$WORKDIR/$i.out
    errf=$WORKDIR/$i.err
    body=$WORKDIR/$i.body

    __run $outf $errf "${(@)BASE}" "$flag"
    rc=$?
    out_bytes=$(wc -c < $outf | tr -d ' ')
    err_bytes=$(wc -c < $errf | tr -d ' ')

    # Тело: сначала stdout, потом stderr — потоки сохранены раздельно, чтобы
    # было видно, куда команда пишет (у openssl вся справка в stderr).
    cat $outf $errf > $body
    __clean $body

    h=$(__hash_of $body)
    ROWS+=("${(j: :)BASE} $flag"$'\t'$rc$'\t'$out_bytes$'\t'$err_bytes$'\t'$h$'\t'$body)
  done
}

# ---------------------------------------------------------------------------
# Группировка: одинаковые ответы схлопываются, разные остаются все
# ---------------------------------------------------------------------------

# Ничего не выбираем — только склеиваем байт-в-байт одинаковые ответы.
# Порядок групп — порядок флагов, то есть без оценок.
__group() {
  local row source
  local -a f=() g=()
  local -i gi

  GROUPS=()
  GROUP_INDEX=()

  for row in "${(@)ROWS}"; do
    f=("${(@ps:\t:)row}")

    if (( ${+GROUP_INDEX[$f[5]]} )); then
      # Такой ответ уже есть: дописываем источник.
      gi=$GROUP_INDEX[$f[5]]
      g=("${(@ps:\t:)GROUPS[gi]}")
      g[1]+=", $f[1]"
      GROUPS[gi]=$(print -r -- "${(pj:\t:)g}")
    else
      GROUPS+=("$f[1]"$'\t'"$f[2]"$'\t'"$f[3]"$'\t'"$f[4]"$'\t'"$f[6]")
      GROUP_INDEX[$f[5]]=${#GROUPS}
    fi
  done
}

# ---------------------------------------------------------------------------
# Запись артефакта: шапка + все группы
# ---------------------------------------------------------------------------

__write_artifact() {
  local group
  local -a g=()
  local -i n=0
  local -i total=${#GROUPS}

  {
    for group in "${(@)GROUPS}"; do
      (( n++ ))
      g=("${(@ps:\t:)group}")
      # Один разделитель на блок: всё, что нужно знать, — код, потоки, источники.
      print -r -- "===== block $n/$total | rc=$g[2] | stdout=$g[3] stderr=$g[4] | sources: $g[1] ====="
      print -r -- ''
      print -rn -- "$(<$g[5])"
      print -r -- ''
    done
  } > $ARTIFACT
}

# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------

__main() {
  __parse_args "$@" || return 2
  __check_command || return 3
  __prepare_outdir || return 2

  trap 'rm -rf -- "$WORKDIR"' EXIT INT TERM

  # Мягкая проверка согласованности: дерево уже собрано другим флагом.
  local flagfile="${OUTDIR:h}/flag"
  if (( ${#OPT_USER_FLAGS} == 1 )) && [[ -f $flagfile ]]; then
    local known
    known=$(<$flagfile)
    known=${known##[[:space:]]#}
    known=${known%%[[:space:]]#}
    if [[ $known != $OPT_USER_FLAGS[1] ]]; then
      print -u2 "probe.zsh: внимание: дерево ${OUTDIR:h} собрано флагом $known, сейчас $OPT_USER_FLAGS[1]"
    fi
  fi

  __collect
  __group
  __write_artifact

  local group
  local -a g=()
  local -i n=0
  print -r -- "file: $ARTIFACT"
  print -r -- "groups: ${#GROUPS}"
  for group in "${(@)GROUPS}"; do
    (( n++ ))
    g=("${(@ps:\t:)group}")
    print -r -- "  [$n] $g[1]  (rc=$g[2], stdout=$g[3], stderr=$g[4])"
  done
  return 0
}

__main "$@"
exit $?
