# Keep the login environment supplied by the OS, SSH or service manager.
# Add existing package-manager paths without changing their precedence.
typeset -U path
for _zsh_public_dir in /usr/local/bin /usr/local/sbin /opt/homebrew/bin /opt/homebrew/sbin "$HOME/.local/bin" "$HOME/.cargo/bin"; do
  if [[ -d $_zsh_public_dir ]]; then
    path+=("$_zsh_public_dir")
  fi
done
export PATH
unset _zsh_public_dir
typeset -g ZSH_PUBLIC_ROOT=${${(%):-%N}:A:h}
_zsh_public_addon_loader=$ZSH_PUBLIC_ROOT/zshlib/local-addon.zsh
if [[ ${_zsh_public_addon_loader:A} == $ZSH_PUBLIC_ROOT/zshlib/local-addon.zsh && -f $_zsh_public_addon_loader ]]; then
  source "$_zsh_public_addon_loader" login
fi
unset _zsh_public_addon_loader
