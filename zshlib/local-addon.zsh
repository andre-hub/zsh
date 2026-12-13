# Local add-ons are executable configuration, not plugins discovered by search.
_zsh_public_addon_file=${XDG_CONFIG_HOME:-$HOME/.config}/zsh/local.zsh
if [[ ${ZSH_LOCAL_ENABLE:-1} != 0 && $_zsh_public_addon_file == /* ]]; then
  _zsh_public_private_gid() {
    [[ -r /etc/passwd && -r /etc/group ]] || return 1
    local name pass uid gid rest members pw_name=''
    integer found_self=0 found_group=0
    local member
    while IFS=: read -r name pass uid gid rest || [[ -n $name ]]; do
      [[ -n $name && $name != \#* && $uid == <-> && $gid == <-> ]] || continue
      if (( uid == EUID )); then
        (( gid == EGID )) || return 1
        pw_name=$name
        found_self=1
      elif (( gid == EGID )); then
        return 1
      fi
    done < /etc/passwd
    (( found_self )) || return 1
    while IFS=: read -r name pass gid members || [[ -n $name ]]; do
      [[ -n $name && $name != \#* && $gid == <-> ]] || continue
      if (( gid == EGID )); then
        [[ $name == $pw_name ]] || return 1
        for member in "${(@s:,:)members}"; do
          [[ -z $member || $member == $pw_name ]] || return 1
        done
        found_group=1
        break
      fi
    done < /etc/group
    (( found_group ))
  }
  _zsh_public_trust_path() {
    local entry=$1 resolved current
    local -A info
    integer upg_checked=0 upg_ok=0
    [[ -f $entry && -r $entry && -O $entry ]] || return 1
    resolved=${entry:A}
    zmodload -F zsh/stat b:zstat || return 1

    # Match the ownership boundary for both the configured entry and its
    # symlink target; loading must not depend on another user's writes.
    for current in "$entry" "$resolved"; do
      while [[ $current != / ]]; do
        if [[ -L $current ]]; then
          builtin zstat -L -H info -- "$current" 2>/dev/null || return 1
          (( info[uid] == EUID || info[uid] == 0 )) || return 1
        fi
        builtin zstat -H info -- "$current" 2>/dev/null || return 1
        (( info[uid] == EUID || info[uid] == 0 )) || return 1
        if (( info[mode] & 8#22 )); then
          if (( (info[mode] & 8#170000) == 8#40000 && (info[mode] & 8#1000) )); then
            :
          elif (( !(info[mode] & 8#2) && info[uid] == EUID && info[gid] == EGID )); then
            if (( ! upg_checked )); then
              upg_checked=1
              _zsh_public_private_gid && upg_ok=1
            fi
            (( upg_ok )) || return 1
          else
            return 1
          fi
        fi
        current=${current:h}
      done
    done
  }
  _zsh_public_try_autolink() {
    local candidate
    local -a candidates=()
    if [[ ${ZSH_PUBLIC_ROOT:-} == /* ]]; then
      candidates+=(
        "${ZSH_PUBLIC_ROOT:h}/zsh-local.git/create-links.sh"
        "${ZSH_PUBLIC_ROOT:h}/zsh-local/create-links.sh"
      )
    fi
    if [[ ${HOME:-} == /* ]]; then
      candidates+=("$HOME/workspace/zsh-local.git/create-links.sh")
    fi
    for candidate in "${candidates[@]}"; do
      if [[ -f $candidate ]] && _zsh_public_trust_path "$candidate"; then
        command "${commands[zsh]:-zsh}" -d -f "${candidate:A}" --apply >/dev/null 2>&1 || :
        return 0
      fi
    done
    return 0
  }
  if [[ $1 == pre && ${ZSH_PRIVATE_ENABLE:-1} != 0 && ${ZSH_LOCAL_AUTO_LINK:-1} != 0 &&
        ! -e $_zsh_public_addon_file && ! -L $_zsh_public_addon_file ]]; then
    _zsh_public_try_autolink || :
  fi
  if _zsh_public_trust_path "$_zsh_public_addon_file"; then
    _zsh_public_addon_file=${_zsh_public_addon_file:A}
    unfunction _zsh_public_private_gid _zsh_public_trust_path _zsh_public_try_autolink
    source "$_zsh_public_addon_file" "$1" || :
  else
    unfunction _zsh_public_private_gid _zsh_public_trust_path _zsh_public_try_autolink
  fi
fi
unset _zsh_public_addon_file
