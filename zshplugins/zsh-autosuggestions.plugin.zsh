# Use only a trusted system package. The default history strategy never runs completers.
[[ -o interactive && ${TERM:-dumb} != dumb ]] || return 0
(( ! $+widgets[autosuggest-accept] )) || return 0

() {
  emulate -L zsh
  zmodload -F zsh/stat b:zstat || return 0
  local file resolved ancestor
  local -A info
  for file in \
    /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
    /usr/local/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
    /usr/local/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
    /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
    /opt/homebrew/share/zsh-autosuggestions/zsh-autosuggestions.zsh; do
    [[ -r $file && -f $file ]] || continue
    resolved=${file:A}
    case $resolved in
      (/usr/share/*|/usr/local/share/*|/opt/homebrew/Cellar/zsh-autosuggestions/*|/opt/homebrew/share/*)) ;;
      (*) continue ;;
    esac
    ancestor=$resolved
    while [[ $ancestor != / ]]; do
      builtin zstat -H info -- "$ancestor" 2>/dev/null || break
      (( info[uid] == 0 && !(info[mode] & 8#22) )) || break
      ancestor=${ancestor:h}
    done
    [[ $ancestor == / ]] || continue
    if (( ! ${+ZSH_AUTOSUGGEST_STRATEGY} )); then
      typeset -ga ZSH_AUTOSUGGEST_STRATEGY=(history)
    fi
    source "$resolved"
    return $?
  done
  return 0
}
