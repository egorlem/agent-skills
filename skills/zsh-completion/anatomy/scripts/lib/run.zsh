# run.zsh — запуск команды с таймаутом и нормализованной средой.
#
# lib_run <cwd> <outf> <errf> <timeout_sec> <cmd> [args...]
#   Запускает <cmd> в <cwd>, stdout и stderr раздельно в файлы, возвращает rc.
#   Watchdog убивает команду по истечении таймаута (timeout/gtimeout в macOS нет).

lib_run() {
  emulate -L zsh
  local cwd=$1 outf=$2 errf=$3 timeout=$4
  shift 4

  ( cd -- "$cwd" 2>/dev/null || exit 1
    export LC_ALL=C LANG=C NO_COLOR=1 TERM=dumb COLUMNS=200
    export PAGER=cat GIT_PAGER=cat MANPAGER=cat
    exec "$@" ) >$outf 2>$errf &
  local pid=$!
  ( sleep $timeout; kill -TERM $pid 2>/dev/null ) &
  local watchdog=$!

  wait $pid
  local -i rc=$?

  kill -TERM $watchdog 2>/dev/null
  wait $watchdog 2>/dev/null

  return $rc
}
