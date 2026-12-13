# Portable interactive defaults; preserve caller-provided environment values.
export EDITOR="${EDITOR:-vim}"
export VISUAL="${VISUAL:-$EDITOR}"
export PAGER="${PAGER:-less}"
export LESS="${LESS:--R -F -X}"
if [[ ${ZSH_CONSOLE_PALETTE:-0} != 1 && ${TERM:-dumb} != dumb ]]; then
  export COLORTERM="${COLORTERM:-truecolor}"
fi
if [[ -z ${LANG:-} ]]; then
  export LANG="en_US.UTF-8"
fi

if [[ -o interactive && ${TERM:-dumb} != dumb ]]; then
  if (( $+commands[lesspipe] )); then
    eval "$(command lesspipe)"
  elif (( $+commands[lesspipe.sh] )); then
    eval "$(command lesspipe.sh)"
  fi
fi

if [[ -z ${debian_chroot:-} && -r /etc/debian_chroot ]]; then
  debian_chroot=$(</etc/debian_chroot)
fi

setopt autocd correct rmstarwait nobeep interactivecomments hist_find_no_dups
