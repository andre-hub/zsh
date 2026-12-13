# Set terminal window and tab/icon title for interactive terminals.
[[ -o interactive && ${TERM:-dumb} != dumb ]] || return 0

function title {
  emulate -L zsh
  setopt prompt_subst

  [[ ${EMACS:-} == *term* ]] && return 0
  : ${2=$1}

  case ${TERM:-} in
    cygwin|xterm*|putty*|rxvt*|ansi)
      print -Pn "\e]2;$2:q\a"
      print -Pn "\e]1;$1:q\a"
      ;;
    screen*|tmux*)
      print -Pn "\ek$1:q\e\\"
      ;;
    *)
      if [[ ${TERM_PROGRAM:-} == iTerm.app ]]; then
        print -Pn "\e]2;$2:q\a"
        print -Pn "\e]1;$1:q\a"
      elif [[ -n ${terminfo[fsl]:-} && -n ${terminfo[tsl]:-} ]]; then
        echoti tsl
        print -Pn "$1"
        echoti fsl
      fi
      ;;
  esac
}

ZSH_THEME_TERM_TAB_TITLE_IDLE="%15<..<%~%<<"
ZSH_THEME_TERM_TITLE_IDLE="%n@%m: %~"

function omz_termsupport_precmd {
  emulate -L zsh
  [[ ${DISABLE_AUTO_TITLE:-false} == true ]] && return 0
  title "$ZSH_THEME_TERM_TAB_TITLE_IDLE" "$ZSH_THEME_TERM_TITLE_IDLE"
}

function omz_termsupport_preexec {
  emulate -L zsh
  setopt extended_glob
  [[ ${DISABLE_AUTO_TITLE:-false} == true ]] && return 0
  local CMD=${1[(wr)^(*=*|sudo|ssh|mosh|rake|-*)]:gs/%/%%}
  local LINE=${2:gs/%/%%}
  title '$CMD' '%100>...>$LINE%<<'
}

autoload -Uz add-zsh-hook
add-zsh-hook precmd omz_termsupport_precmd
add-zsh-hook preexec omz_termsupport_preexec
