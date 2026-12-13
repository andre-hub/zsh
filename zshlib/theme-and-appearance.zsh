# Built-in prompt: no external theme or host configuration.
autoload -U colors && colors
export LSCOLORS='Gxfxcxdxbxegedabagacad'
if [[ ${DISABLE_LS_COLORS:-false} != true && ${TERM:-dumb} != dumb ]]; then
  case $OSTYPE in
    linux*)
      if (( $+commands[dircolors] )); then
        eval "$(command dircolors -b)"
        if (( $+functions[_zsh_console_palette_ls_colors] )); then
          _zsh_console_palette_ls_colors
        fi
      fi
      alias ls='ls --color=auto'
      if [[ ${ZSH_CONSOLE_PALETTE:-0} == 1 ]]; then
        export LS_COLORS=${LS_COLORS-di=01;36}
      fi
      ;;
    freebsd*|darwin*) alias ls='ls -G' ;;
  esac
fi
setopt auto_cd multios prompt_subst
# Dark blue is hard to read on traditional text consoles.
_zsh_theme_dir_color=blue
if [[ ${ZSH_CONSOLE_PALETTE:-0} == 1 ]]; then
  _zsh_theme_dir_color=cyan
fi
PROMPT="%F{green}%n@%m%f:%F{${_zsh_theme_dir_color}}%~%f%# "
unset _zsh_theme_dir_color

if [[ -o interactive && ${TERM:-dumb} != dumb ]]; then
  autoload -Uz add-zsh-hook vcs_info
  zstyle ':vcs_info:*' enable git
  zstyle ':vcs_info:*:*' formats '(%b)'
  zstyle ':vcs_info:*:*' actionformats '(%b|%a)'
  zstyle ':vcs_info:*:*' check-for-changes true
  add-zsh-hook precmd vcs_info
  RPROMPT='${vcs_info_msg_0_}'
fi
