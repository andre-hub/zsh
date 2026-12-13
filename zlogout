typeset -g ZSH_PUBLIC_ROOT=${${(%):-%N}:A:h}
_zsh_public_addon_loader=$ZSH_PUBLIC_ROOT/zshlib/local-addon.zsh
if [[ ${_zsh_public_addon_loader:A} == $ZSH_PUBLIC_ROOT/zshlib/local-addon.zsh && -f $_zsh_public_addon_loader ]]; then
  source "$_zsh_public_addon_loader" logout
fi
unset _zsh_public_addon_loader

# Clear the console when leaving the primary interactive terminal unless opted out.
if [[ -o interactive && -t 1 && ${SHLVL:-0} == 1 && ${ZSH_CLEAR_CONSOLE_ON_LOGOUT:-1} != 0 ]]; then
  if [[ -x /usr/bin/clear_console ]]; then
    /usr/bin/clear_console -q
  elif (( $+commands[clear] )); then
    command clear
  fi
fi
