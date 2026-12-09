# hash.zsh — sha256 для файла и строки.
#
# Единый выбор инструмента (shasum / sha256sum). Без инструмента:
# для файла возвращается '-', для текста — "-$RANDOM" (не даёт ложной
# дедупликации). Расхождение унаследовано от probe/merge и сохранено,
# чтобы рефакторинг не менял поведение.

lib_sha256_file() {
  emulate -L zsh
  local f=$1
  if (( $+commands[shasum] )); then
    shasum -a 256 < "$f" | cut -d' ' -f1
  elif (( $+commands[sha256sum] )); then
    sha256sum < "$f" | cut -d' ' -f1
  else
    print -r -- '-'
  fi
}

lib_sha256_text() {
  emulate -L zsh
  local text=$1
  if (( $+commands[shasum] )); then
    print -rn -- "$text" | shasum -a 256 | cut -d' ' -f1
  elif (( $+commands[sha256sum] )); then
    print -rn -- "$text" | sha256sum | cut -d' ' -f1
  else
    print -r -- "-$RANDOM"
  fi
}
