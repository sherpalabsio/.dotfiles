# Use fzf to pick processes and kill them (default signal: 9)
kill_process() {
  local pid

  if [ "$UID" != "0" ]; then
    pid=$(
      ps -f -u $UID |
        sed 1d |
        fzf -m \
            --layout=reverse \
            --margin=19%,11% \
            --ansi \
            --color fg:-1,bg:-1,hl:46,fg+:40,bg+:233,hl+:46 \
            --color prompt:166,border:46 \
            --border=sharp \
            --prompt="➤  " \
            --pointer="➤ " \
            --marker="➤ " |
        awk '{print $2}'
    )
  else
    pid=$(ps -ef | sed 1d | fzf -m | awk '{print $2}')
  fi

  [ -n "$pid" ] && echo $pid | xargs kill -${1:-9}
}
