# Automatically attach or create a tmux session on interactive TTY SSH logins.
# Set ZSH_ENABLE_TMUX_AUTOSTART=0 before starting zsh to opt out.
[[ -o interactive && ${TERM:-dumb} != dumb ]] || return 0

_zsh_tmux_ssh_autostart() {
  [[ -n ${_ZSH_TMUX_SSH_AUTOSTART_DONE:-} ]] && return 0
  export _ZSH_TMUX_SSH_AUTOSTART_DONE=1

  [[ ${ZSH_ENABLE_TMUX_AUTOSTART:-1} != 0 ]] || return 0
  [[ -z ${TMUX:-} && ${TERM:-dumb} != screen* && ${TERM:-dumb} != dumb ]] || return 0
  [[ -n ${SSH_CONNECTION:-} && -t 0 && -t 1 ]] || return 0
  (( $+commands[tmux] )) || return 0

  local session=${ZSH_TMUX_SSH_SESSION:-main}
  if command tmux has-session -t "$session" 2>/dev/null; then
    exec "${commands[tmux]}" -2 attach-session -t "$session"
  else
    exec "${commands[tmux]}" -2 new-session -s "$session"
  fi
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _zsh_tmux_ssh_autostart
