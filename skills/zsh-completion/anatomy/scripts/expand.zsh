#!/usr/bin/env zsh
# expand.zsh — развернуть список узлов с ОДНИМ флагом справки.
#
# Контракт строгий: флаг обязателен и передаётся первым аргументом.
# Скрипт не выбирает флаг, не пробует другие и ничего не додумывает.
#
#   expand.zsh [-o DIR] [-t SEC] [--force] <флаг> <узел>...
#
# Пример:
#   expand.zsh --help pi.install pi.remove
#   expand.zsh -h 'pi auth' pi.auth.login
#   expand.zsh -l npm                 # флаг -l; у npm это расширенный список команд
#
# Узел задаётся путём или argv:
#   pi.install      pi.auth.login      'pi install'      'pi auth login'
# Имя каталога всегда точечное: DIR/pi.install/help.txt
#
# Что делает для каждого узла:
#   1. если DIR/<узел>/help.txt уже есть и нет --force — пропускает;
#   2. иначе зовёт probe.zsh с переданным флагом;
#   3. печатает строку результата: ok | skip | fail.
#
# Маркер флага: DIR/flag. Пишется при первом запуске, читается всеми
# скриптами. Одно дерево = один флаг: собирать половину узлов одним флагом,
# половину другим — не сценарий, а авария. --force перезаписывает маркер.
#
# Опции:
#   -o DIR     корень дерева улик (по умолчанию ./evidence)
#   -t SEC     таймаут попытки, уходит в probe.zsh (по умолчанию 3)
#   --force    пересобрать даже то, что уже есть
#
# Проверка узлов (до любого запуска):
#   * имя не может содержать <>[]{}()|*"'`$ — такие символы бывают только в
#     описаниях синтаксиса ("pi <command> --help"), а не в именах команд;
#   * имя не может содержать '..' и не может начинаться с '/' или '~' —
#     иначе узел уводит запись за пределы DIR;
#   * остальное разрешено: буквы, цифры, точка, дефис, подчёркивание, +, @, :
#     (g++, python3.11, foo_bar — законные имена).
# Зачем: узел из справки — это запуск программы с этим аргументом. Строка
# "pi <command> --help" превратилась бы в запуск `pi <command>`, а для pi
# позиционный аргумент — это сообщение модели: деньги и время вместо ошибки.
#
# Коды возврата:
#   0  ни одного fail
#   1  не передан флаг, не переданы узлы, или хотя бы один узел не дал справки
#   2  ошибка использования (неизвестная опция, битые аргументы опции)

emulate -L zsh
setopt extendedglob

typeset -g SCRIPT_NAME=${0:t}
typeset -g SELF=${0:A:h}

typeset -g  ROOT='./evidence'
typeset -gi TIMEOUT=3
typeset -gi FORCE=0

typeset -g  FLAG=''          # единственный флаг справки; выбирается на шаге probe
typeset -ga NODES=()
typeset -ga OK=() SKIP=() FAIL=()

__usage() {
  print -u2 "usage: $SCRIPT_NAME [-o DIR] [-t SEC] [--force] <флаг> <узел>..."
  print -u2 "  пример: $SCRIPT_NAME --help pi.install pi.remove"
}

# Путь узла -> имя каталога: пробелы и кавычки убираем, пробел = точка.
__node_dirname() {
  local node=$1
  node=${node##[[:space:]]#}
  node=${node%%[[:space:]]#}
  node=${node#\'}
  node=${node%\'}
  node=${node#\"}
  node=${node%\"}
  node=${node// /.}
  node=${node%\*}          # docker помечает плагины звёздочкой: buildx* -> buildx
  print -r -- $node
}

# Есть ли в шапках блоков файла этот флаг (последнее слово источника).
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

# Проверка узла: 0 — годится, 1 — нет (причина печатается).
__node_problem() {
  local node=$1

  if [[ -z $node ]]; then
    print -r -- 'пустое имя'
    return 1
  fi

  # Метасимволы синтаксиса: в именах команд не встречаются.
  if [[ $node == *[\<\>\[\]\{\}\(\)\|\*\"\'\`\$]* ]]; then
    print -r -- "метасимволы синтаксиса (< > [ ] { } ( ) | * \" ' \` \$): это описание из справки, а не команда"
    return 1
  fi

  # Никаких выходов за пределы DIR.
  if [[ $node == /* || $node == '~'* ]]; then
    print -r -- 'абсолютный путь'
    return 1
  fi
  if [[ $node == (..|*/..|../*|*/../*) ]]; then
    print -r -- 'содержит ..'
    return 1
  fi

  return 0
}

# Путь узла -> argv: pi.auth.login -> pi auth login.
__argv_of() {
  local node=$1
  local -a parts=("${(@s:.:)node}")
  print -rl -- "${(@)parts}"
}

# Один узел: собрать справку переданным флагом, если её ещё нет.
__expand_one() {
  local node=$1
  local dir="$ROOT/$node"

  if [[ -f "$dir/help.txt" ]] && (( ! FORCE )); then
    if __file_has_flag "$dir/help.txt" "$FLAG"; then
      SKIP+=($node)
      printf '  skip  %-28s %s\n' "$node" "$dir/help.txt"
      return 0
    fi
    # Файл есть, но собран другим флагом — это не «уже готово», это устарело.
    printf '  redo  %-28s был собран не флагом %s\n' "$node" "$FLAG"
  fi

  local -a argv=()
  argv=("${(@f)$(__argv_of $node)}")

  "${commands[zsh]:-/bin/zsh}" "$SELF/probe.zsh" -f "$FLAG" -o "$dir" -t "$TIMEOUT" "${(@)argv}" >/dev/null
  local -i rc=$?

  if (( rc == 0 )) && [[ -f "$dir/help.txt" ]]; then
    OK+=($node)
    printf '  ok    %-28s %s\n' "$node" "$dir/help.txt"
    return 0
  fi

  FAIL+=($node)
  printf '  fail  %-28s probe rc=%d\n' "$node" $rc
  return 1
}

__main() {
  # Опции разбираем только до первого позиционного аргумента:
  # сам флаг начинается с '-' и опцией не является.
  while (( $# )); do
    case $1 in
      (-o)
        shift; (( $# )) || { print -u2 'expand.zsh: -o требует каталог'; return 2 }
        ROOT=$1; shift
        ;;
      (-t)
        shift; (( $# )) || { print -u2 'expand.zsh: -t требует число'; return 2 }
        TIMEOUT=$1; shift
        ;;
      (--force) FORCE=1; shift ;;
      (--)
        shift; break
        ;;
      (*) break ;;
    esac
  done

  if (( ! $# )); then
    print -u2 'expand.zsh: не передан флаг справки'
    __usage
    return 1
  fi

  FLAG=$1
  shift

  if [[ $FLAG != -* ]]; then
    print -u2 "expand.zsh: первым аргументом должен быть флаг справки, получено: $FLAG"
    __usage
    return 1
  fi

  if (( ! $# )); then
    print -u2 'expand.zsh: не переданы узлы (команды), которые надо развернуть'
    __usage
    return 1
  fi

  local node dirname problem
  for node in "$@"; do
    if [[ $node == -* ]]; then
      print -u2 "expand.zsh: узел не может начинаться с '-': $node"
      print -u2 'опции (-o, -t, --force) идут ДО флага'
      return 2
    fi
    dirname=$(__node_dirname $node)
    if ! problem=$(__node_problem $dirname); then
      print -u2 "expand.zsh: негодный узел: $dirname"
      print -u2 "  причина: $problem"
      return 2
    fi
  done

  # Маркер дерева: один флаг на всё дерево.
  local flagfile="$ROOT/flag"
  mkdir -p -- $ROOT
  if [[ -f $flagfile ]]; then
    local known
    known=$(<$flagfile)
    if [[ $known != $FLAG ]] && (( ! FORCE )); then
      print -u2 "expand.zsh: дерево собрано флагом $known ($flagfile), запрошен $FLAG"
      print -u2 '  пересобрать всё новым флагом: --force'
      print -u2 '  или взять другой каталог: -o'
      return 2
    fi
    print -r -- "$FLAG" > $flagfile
  else
    print -r -- "$FLAG" > $flagfile
  fi

  NODES=("$@")

  print -r -- "дерево: $ROOT"
  print -r -- "флаг:   $FLAG"
  print -r -- "маркер: $ROOT/flag"
  print -r -- "узлов:  ${#NODES}"

  for node in "${(@)NODES}"; do
    __expand_one "$(__node_dirname $node)"
  done

  print -r -- ''
  print -r -- "ok: ${#OK}   skip: ${#SKIP}   fail: ${#FAIL}"
  (( ${#FAIL} )) && { print -r -- "не дали справки: ${(j:, :)FAIL}"; return 1 }

  return 0
}

__main "$@"
