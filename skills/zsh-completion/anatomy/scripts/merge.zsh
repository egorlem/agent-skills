#!/usr/bin/env zsh
# merge.zsh — собрать все help.txt в один файл для модели.
#
# Вход:  DIR/<узел>/help.txt (их пишет probe через expand)
# Выход: DIR/merged.txt — все блоки всех узлов подряд, с метками узлов
#
# Зачем: модели проще и дешевле читать один файл, чем N файлов по каталогам.
# Скрипт ничего не разбирает и не решает — только складывает.
#
# Дедупликация: если текст блока уже встречался (байт-в-байт по sha256),
# вместо повтора печатается ссылка на первое вхождение. Это экономит токены
# и заодно вскрывает алиасы: `pi uninstall` и `pi remove`, `pi -h` и `pi --help`.
#
# Формат:
#   ##### node: pi
#   ===== block 1/3 | rc=0 | stdout=11191 stderr=0 | sources: pi --help, pi -h =====
#   <текст>
#
#   ===== block 2/3 | … =====
#   <текст>
#
#   ##### node: pi.install
#   ===== block 1/1 | … =====
#   <текст>
#   …
#   ===== dup of pi/block 1 =====          ← тот же текст, что уже был выше
#
# Использование:
#   merge.zsh [-o FILE] <DIR> <команда>
#
# Мерджатся только узлы этой команды: `<команда>` и `<команда>.<подкоманда>…`
# Чужие узлы в том же каталоге игнорируются — в дереве могут лежать
# результаты по нескольким командам сразу.
#
# Согласованность флага: merge читает DIR/flag (его пишет expand) и требует,
# чтобы каждый не-корневой узел был собран этим флагом (последнее слово
# в sources: шапки блока). Расхождения печатаются, код возврата 1.
# Корень — исключение: он собирается probe без -f и содержит все флаги как улики.
#
# Опции:
#   -o FILE    куда писать (по умолчанию DIR/merged.<команда>.txt)
#   -h         эта справка
#
# Коды возврата:
#   0  файл собран
#   1  в DIR нет ни одного help.txt
#   2  ошибка использования

emulate -L zsh
setopt extendedglob

typeset -g SCRIPT_NAME=${0:t}
typeset -g SELF=${0:A:h}

typeset -g  DIR=''
typeset -g  CMD=''
typeset -g  OUTFILE=''
typeset -gA SEEN=()          # sha256 -> "узел/block N"

typeset -gi NODES=0 BLOCKS=0 DUPS=0 RC_OK=0 RC_BAD=0
typeset -g  TREE_FLAG=''
typeset -ga FLAG_MISMATCH=()
typeset -g  ROOT_NODE=''
typeset -ga ORDERED=()

__usage() {
  print -u2 "usage: $SCRIPT_NAME [-o FILE] <DIR> <команда>"
  print -u2 "  пример: $SCRIPT_NAME tree pi"
  return 2
}

# Есть ли в шапках блоков файла этот флаг.
__file_has_flag() {
  local file=$1 flag=$2 line src item
  while IFS= read -r line; do
    [[ $line == '===== block '* ]] || continue
    src=${line#*sources: }
    src=${src% =====}
    for item in ${(s:,:)src}; do
      item=${item##[[:space:]]#}
      item=${item%%[[:space:]]#}
      [[ ${item##* } == $flag ]] && return 0
    done
  done < $file
  return 1
}

__hash_of_text() {
  local text=$1
  if (( $+commands[shasum] )); then
    print -rn -- "$text" | shasum -a 256 | cut -d' ' -f1
  elif (( $+commands[sha256sum] )); then
    print -rn -- "$text" | sha256sum | cut -d' ' -f1
  else
    print -r -- "-$RANDOM"
  fi
}

# Узлы: корень первым (в нём меньше всего точек), остальные по алфавиту.
# Заполняет ORDERED; 1 — если help.txt нет ни у одного узла.
__list_nodes() {
  local node
  local -a all=() ordered=()
  local dots
  local -i level

  ORDERED=()

  for node in $DIR/*(N/); do
    [[ -f "$node/help.txt" ]] || continue
    node=${node:t}
    # Только узлы этой команды: `pi` и `pi.*`. Чужие игнорируются.
    [[ $node == $CMD || $node == "$CMD".* ]] || continue
    all+=($node)
  done

  (( ${#all} )) || return 1

  all=(${(o)all})
  for (( level = 0; level <= 5; level++ )); do
    for node in "${(@)all}"; do
      dots=${node//[^.]/}
      (( ${#dots} == level )) && ordered+=($node)
    done
  done

  (( ${#ordered} )) || return 1

  ROOT_NODE=$ordered[1]
  ORDERED=("${(@)ordered}")
  return 0
}

# Один узел: напечатать шапку и его блоки.
__emit_node() {
  local node=$1
  local file="$DIR/$node/help.txt"
  local text line hash
  local -a lines=()
  local -i in_block=0 block_no=0

  (( NODES++ ))
  print -r -- "##### node: $node"
  print -r -- ''

  # Разбираем файл построчно: новый блок начинается строкой "===== block".
  local block_header='' block_body=''
  lines=("${(@f)$(<$file)}")

  for line in "${(@)lines}"; do
    if [[ $line == '===== block '* ]]; then
      (( in_block )) && __flush_block "$node" $block_no "$block_header" "$block_body"
      (( block_no++ ))
      block_header=$line
      block_body=''
      in_block=1
      continue
    fi
    (( in_block )) || continue
    block_body+=$line$'\n'
  done
  (( in_block )) && __flush_block "$node" $block_no "$block_header" "$block_body"
}

# Блок: дедуп по тексту, затем печать.
__flush_block() {
  local node=$1 block_no=$2 header=$3 body=$4
  local hash rc

  (( BLOCKS++ ))

  # Считаем факты о кодах возврата: это не суждение, а статистика по дереву.
  rc=${${(M)${(s: :)header}:#rc=*}[1]:-rc=?}
  if [[ $rc == rc=0 ]]; then (( RC_OK++ )); else (( RC_BAD++ )); fi

  hash=$(__hash_of_text "$body")

  if [[ -n ${SEEN[$hash]:-} ]]; then
    # Шапку сохраняем: в ней rc, потоки и источники этого узла — это факты.
    # Вместо текста — ссылка на первое вхождение.
    (( DUPS++ ))
    print -r -- "$header"
    print -r -- "[тот же текст, что ${SEEN[$hash]}]"
    print -r -- ''
    return
  fi

  SEEN[$hash]="$node/block $block_no"
  print -r -- "$header"
  print -rn -- "$body"
  print -r -- ''
}

__main() {
  while (( $# )); do
    case $1 in
      (-h|--help) __usage; return 0 ;;
      (-o) shift; (( $# )) || { __usage; return 2 }; OUTFILE=$1; shift ;;
      (--) shift; break ;;
      (-*) print -u2 "неизвестная опция: $1"; return 2 ;;
      (*) break ;;
    esac
  done

  (( $# == 2 )) || { __usage; return 2 }
  DIR=$1
  CMD=$2
  [[ -d $DIR ]] || { print -u2 "нет каталога: $DIR"; return 2 }

  if ! __list_nodes; then
    print -u2 "в $DIR нет ни одного help.txt для: $CMD"
    return 1
  fi

  # Маркер флага и проверка узлов (корень не проверяем: он собран без -f).
  if [[ -f "$DIR/flag" ]]; then
    TREE_FLAG=$(<$DIR/flag)
    TREE_FLAG=${TREE_FLAG##[[:space:]]#}
    TREE_FLAG=${TREE_FLAG%%[[:space:]]#}
    local n
    for n in "${(@)ORDERED}"; do
      [[ $n == $CMD ]] && continue
      __file_has_flag "$DIR/$n/help.txt" "$TREE_FLAG" || FLAG_MISMATCH+=($n)
    done
  else
    print -u2 "merge.zsh: нет маркера $DIR/flag — согласованность флага не проверена"
  fi

  [[ -n $OUTFILE ]] || OUTFILE="$DIR/merged.$CMD.txt"

  {
    print -r -- "# merged: $DIR"
    print -r -- "# command: $CMD"
    print -r -- "# nodes:  ${#ORDERED}"
    print -r -- ''
    local node
    for node in "${(@)ORDERED}"; do
      __emit_node $node
    done
  } > $OUTFILE

  print -r -- "file:   $OUTFILE"
  print -r -- "command: $CMD"
  print -r -- "nodes:  $NODES"
  print -r -- "blocks: $BLOCKS (уникальных: $(( BLOCKS - DUPS )), повторов: $DUPS)"
  print -r -- "rc:     rc=0: $RC_OK, rc!=0: $RC_BAD   (rc!=0 — это ответы-ошибки)"
  if [[ -n $TREE_FLAG ]]; then
    print -r -- "flag:   $TREE_FLAG (узлов с другим флагом: ${#FLAG_MISMATCH})"
    (( ${#FLAG_MISMATCH} )) && print -r -- "        не тем флагом: ${(j:, :)FLAG_MISMATCH}"
  fi
  print -r -- "bytes:  $(wc -c < $OUTFILE | tr -d ' ')"

  (( ${#FLAG_MISMATCH} )) && return 1
  return 0
}

__main "$@"
