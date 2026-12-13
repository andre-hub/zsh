# Lazy syntax highlighting for interactive terminals.
[[ -o interactive && ${TERM:-dumb} != dumb ]] || return 0

_zsh_lazy_load_syntax_highlighting() {
  if [[ -n ${_ZSH_SYNTAX_HIGHLIGHTING_LOADED:-} ]]; then
    return 0
  fi

  local candidate resolved=''
  for candidate in \
    /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
    /usr/local/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
    /opt/homebrew/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
    if [[ -r $candidate && -f $candidate ]]; then
      resolved=$candidate
      break
    fi
  done

  if [[ -z $resolved && -n ${ZSH_PUBLIC_ROOT:-} ]]; then
    candidate=$ZSH_PUBLIC_ROOT/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
    if [[ ${candidate:A} == $ZSH_PUBLIC_ROOT/zsh-syntax-highlighting/* && -f $candidate && -r $candidate ]]; then
      resolved=$candidate
    fi
  fi

  if [[ -z $resolved ]] || ! source "$resolved"; then
    return 1
  fi

  typeset -g _ZSH_SYNTAX_HIGHLIGHTING_LOADED=1

  if (( $+widgets[_zsh_lazy_orig_zle_line_init] )); then
    zle -A _zsh_lazy_orig_zle_line_init zle-line-init
    zle -D _zsh_lazy_orig_zle_line_init
  fi

  add-zsh-hook -d precmd _zsh_lazy_load_syntax_highlighting 2>/dev/null || :
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd _zsh_lazy_load_syntax_highlighting

_zsh_lazy_zle_line_init() {
  _zsh_lazy_load_syntax_highlighting
  if (( $+widgets[_zsh_lazy_orig_zle_line_init] )); then
    zle _zsh_lazy_orig_zle_line_init
  fi
}

if (( $+widgets[zle-line-init] )); then
  zle -A zle-line-init _zsh_lazy_orig_zle_line_init
fi
zle -N zle-line-init _zsh_lazy_zle_line_init
