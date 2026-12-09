# node.zsh — имя узла: нормализация, проверка, разбор в argv.
#
# Узел — это команда как подкаталог evidence: pi.auth.login или 'pi auth login'.

lib_node_normalize() {
  emulate -L zsh
  setopt extendedglob
  local node=$1
  node=${node##[[:space:]]#}
  node=${node%%[[:space:]]#}
  node=${node#\'}
  node=${node%\'}
  node=${node#\"}
  node=${node%\"}
  node=${node// /.}
  node=${node%\*}
  print -r -- "$node"
}

lib_node_validate() {
  emulate -L zsh
  setopt extendedglob
  local node=$1

  if [[ -z $node ]]; then
    print -r -- 'пустое имя'
    return 1
  fi

  if [[ $node == *[\<\>\[\]\{\}\(\)\|\*\"\'\`\$]* ]]; then
    print -r -- "метасимволы синтаксиса (< > [ ] { } ( ) | * \" \' \` \$): это описание из справки, а не команда"
    return 1
  fi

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

lib_node_to_argv() {
  emulate -L zsh
  local node=$1
  local -a parts=("${(@s:.:)node}")
  print -rl -- "${(@)parts}"
}
