# anatomy.zsh — единая точка подключения общих инвариантов anatomy.
#
# Скрипты делают:
#   source "${0:A:h}/lib/anatomy.zsh"
# и получают все lib_* ниже. Модули только объявляют функции; side effects нет.

local libdir=${0:A:h}

source "$libdir/hash.zsh"
source "$libdir/clean.zsh"
source "$libdir/run.zsh"
source "$libdir/block.zsh"
source "$libdir/node.zsh"
source "$libdir/flagfile.zsh"
