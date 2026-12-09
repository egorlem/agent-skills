# clean.zsh — механическая чистка вывода: roff overstrike, CR, BEL, ANSI.

lib_clean_text() {
  emulate -L zsh
  setopt extendedglob
  local text=$1
  text=${text//$'\b'/}
  text=${text//$'\r'/}
  text=${text//$'\a'/}
  text=${text//$'\e'\[[0-9;?]#[A-Za-z~]/}
  print -rn -- "$text"
}

lib_clean_file() {
  emulate -L zsh
  local f=$1 text
  text=$(<$f)
  if [[ $text == *$'\b'* ]] && (( $+commands[col] )); then
    print -rn -- "$text" | col -bx > "$f"
  else
    lib_clean_text "$text" > "$f"
  fi
}
