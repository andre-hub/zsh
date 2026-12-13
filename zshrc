# Repository-local configuration. No external plugin loader.
[[ -o interactive ]] || return 0

# :A resolves the installed .zshrc symlink back into this checkout.
typeset -g ZSH_PUBLIC_ROOT=${${(%):-%N}:A:h}
# In the pre phase, also auto-link a trusted sibling zsh-local checkout if inactive.
_zsh_public_addon_loader=$ZSH_PUBLIC_ROOT/zshlib/local-addon.zsh
if [[ ${_zsh_public_addon_loader:A} == $ZSH_PUBLIC_ROOT/zshlib/local-addon.zsh && -f $_zsh_public_addon_loader ]]; then
  source "$_zsh_public_addon_loader" pre
fi
typeset -U path
for _zsh_public_dir in /usr/local/bin /usr/local/sbin /opt/homebrew/bin /opt/homebrew/sbin "$HOME/.local/bin" "$HOME/.cargo/bin"; do
  if [[ -d $_zsh_public_dir ]]; then
    path+=("$_zsh_public_dir")
  fi
done
export PATH

typeset -ga _zsh_loaded_modules
for _zsh_public_module in \
  console-palette.zsh exports.zsh terminfo-guard.zsh \
  completion.zsh directories.zsh history.zsh key-bindings.zsh \
  edit-command-line.zsh misc.zsh grep.zsh theme-and-appearance.zsh \
  termsupport.zsh git.zsh functions.zsh packer.zsh aliases.zsh \
  media.zsh repo.zsh spectrum.zsh \
  85-lazy-syntax-highlighting.zsh 90-tmux-ssh-autostart.zsh; do
  [[ :${ZSH_PUBLIC_DISABLE_MODULES:-}: == *:${_zsh_public_module}:* ]] && continue
  _zsh_public_file=$ZSH_PUBLIC_ROOT/zshlib/$_zsh_public_module
  if [[ ${_zsh_public_file:A} == $ZSH_PUBLIC_ROOT/zshlib/* && -f $_zsh_public_file ]]; then
    (( ${_zsh_loaded_modules[(Ie)${_zsh_public_file:A}]} )) && continue
    source "$_zsh_public_file"
    _zsh_loaded_modules+=("${_zsh_public_file:A}")
  fi
done
# Optional plugins must be selected by name and remain within this checkout.
typeset -ga _zsh_loaded_plugins
# Trusted bundled UX defaults. An explicit empty selection still disables all plugins.
_zsh_public_plugins=${ZSH_PUBLIC_PLUGINS-git.plugin.zsh:git-alias.plugin.zsh:colored-man-pages.plugin.zsh:tmux.plugin.zsh:fzf-completion.plugin.zsh:fzf-key-bindings.plugin.zsh:zsh-autosuggestions.plugin.zsh}
for _zsh_public_plugin in "${(@s.:.)_zsh_public_plugins}"; do
  [[ -n $_zsh_public_plugin ]] || continue
  _zsh_public_file=$ZSH_PUBLIC_ROOT/zshplugins/$_zsh_public_plugin
  if [[ ${_zsh_public_file:A} == $ZSH_PUBLIC_ROOT/zshplugins/* && -f $_zsh_public_file ]]; then
    (( ${_zsh_loaded_plugins[(Ie)${_zsh_public_file:A}]} )) && continue
    if source "$_zsh_public_file"; then
      _zsh_loaded_plugins+=("${_zsh_public_file:A}")
    else
      print -u2 'zsh: selected plugin failed to load.'
    fi
  else
    print -u2 'zsh: selected plugin missing or outside repository plugin directory.'
  fi
done
unset _zsh_public_dir _zsh_public_module _zsh_public_plugin _zsh_public_file _zsh_public_plugins
if [[ ${_zsh_public_addon_loader:A} == $ZSH_PUBLIC_ROOT/zshlib/local-addon.zsh && -f $_zsh_public_addon_loader ]]; then
  source "$_zsh_public_addon_loader" post
fi
unset _zsh_public_addon_loader
_zsh_public_intro=$ZSH_PUBLIC_ROOT/zshlib/login-intro.zsh
if [[ ${_zsh_public_intro:A} == $ZSH_PUBLIC_ROOT/zshlib/login-intro.zsh && -f $_zsh_public_intro ]]; then
  source "$_zsh_public_intro"
fi
unset _zsh_public_intro
