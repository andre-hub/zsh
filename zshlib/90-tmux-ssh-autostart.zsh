# Automatically attach or create a tmux session on interactive TTY SSH logins.
# Set ZSH_ENABLE_TMUX_AUTOSTART=0 before starting zsh to opt out.
# Leaving tmux also ends the login. If tmux fails or ends within
# ZSH_TMUX_SSH_MIN_SECONDS (default 3), keep this shell: a broken tmux
# configuration must never lock the account out.
[[ -o interactive && ${TERM:-dumb} != dumb ]] || return 0

_zsh_tmux_ssh_autostart() {
  [[ -n ${_ZSH_TMUX_SSH_AUTOSTART_DONE:-} ]] && return 0
  export _ZSH_TMUX_SSH_AUTOSTART_DONE=1

  [[ ${ZSH_ENABLE_TMUX_AUTOSTART:-1} != 0 ]] || return 0
  [[ -z ${TMUX:-} && ${TERM:-dumb} != screen* && ${TERM:-dumb} != dumb ]] || return 0
  [[ -n ${SSH_CONNECTION:-} && -t 0 && -t 1 ]] || return 0
  (( $+commands[tmux] )) || return 0

  local session=${ZSH_TMUX_SSH_SESSION:-main}
  local -a tmux_args=(new-session -s "$session")
  command tmux has-session -t "$session" 2>/dev/null && tmux_args=(attach-session -t "$session")
  integer started=$SECONDS tmux_status=0
  command tmux -2 "${tmux_args[@]}" || tmux_status=$?
  if (( tmux_status == 0 && SECONDS - started >= ${ZSH_TMUX_SSH_MIN_SECONDS:-3} )); then
    exit 0
  fi
  print -u2 'tmux ended immediately or failed; continuing without tmux.'
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _zsh_tmux_ssh_autostart
