# flagfile.zsh — маркер дерева: DIR/flag.
#
# Один флаг на всё дерево. Модуль даёт только примитивы чтения/записи и факт
# расхождения; политику (предупредить / отказаться) решают скрипты.

lib_flagfile_get() {
  emulate -L zsh
  setopt extendedglob
  local dir=$1
  local flagfile="$dir/flag" known
  [[ -f $flagfile ]] || { print -r -- ''; return 1 }
  known=$(<$flagfile)
  known=${known##[[:space:]]#}
  known=${known%%[[:space:]]#}
  print -r -- "$known"
}

lib_flagfile_set() {
  emulate -L zsh
  local dir=$1 flag=$2
  print -r -- "$flag" > "$dir/flag"
}

# 0 — маркер есть и отличается от flag; 1 — маркера нет или он совпадает.
lib_flagfile_differs() {
  emulate -L zsh
  local dir=$1 flag=$2 known
  known=$(lib_flagfile_get "$dir")
  [[ -n $known && $known != $flag ]]
}
