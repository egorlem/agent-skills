# block.zsh — формат шапки блока help.txt:
#   ===== block N/M | rc=0 | stdout=1152 stderr=0 | sources: pi --help, pi -h =====
# Здесь живёт единственное знание о том, как эти поля разбираются.

lib_block_field() {
  emulate -L zsh
  local line=$1 field=$2 src w
  local -a words

  case $field in
    (rc|stdout|stderr)
      words=("${(@s: :)line}")
      for w in "${(@)words}"; do
        if [[ $w == ${field}=* ]]; then
          print -r -- "${w#${field}=}"
          return 0
        fi
      done
      print -r -- ''
      return 1
      ;;
    (sources)
      src=${line#*sources: }
      src=${src% =====}
      print -r -- "$src"
      ;;
    (*)
      print -u2 "lib_block_field: неизвестное поле: $field"
      return 1
      ;;
  esac
}

lib_block_sources() {
  emulate -L zsh
  setopt extendedglob
  local line=$1 src item
  src=$(lib_block_field "$line" sources)
  for item in ${(s:,:)src}; do
    item=${item##[[:space:]]#}
    item=${item%%[[:space:]]#}
    print -r -- "$item"
  done
}

lib_block_rc() {
  emulate -L zsh
  local line=$1 w
  local -a words
  words=("${(@s: :)line}")
  for w in "${(@)words}"; do
    if [[ $w == rc=* ]]; then
      print -r -- "${w#rc=}"
      return 0
    fi
  done
  print -r -- ''
  return 1
}

lib_file_has_flag() {
  emulate -L zsh
  local file=$1 flag=$2 line item
  while IFS= read -r line; do
    [[ $line == '===== block '* ]] || continue
    for item in ${(f)"$(lib_block_sources "$line")"}; do
      [[ ${item##* } == $flag ]] && return 0
    done
  done < "$file"
  return 1
}
