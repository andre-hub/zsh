# Only human terminal starts get the banner; batch SSH must stay silent.
[[ -o interactive && -t 0 && -t 1 && ${TERM:-dumb} != dumb &&
   ${ZSH_LOGIN_INTRO:-1} != 0 && -z ${_zsh_public_login_intro_shown:-} ]] || return 0
typeset -g _zsh_public_login_intro_shown=1

() {
  emulate -L zsh
  local system version key value id codename debian_version label now up
  local host=${HOST//[^A-Za-z0-9._-]/?}
  local login=${LOGNAME:-${USER:-}}
  login=${login//[^A-Za-z0-9._-]/?}
  system=$(command uname -s 2>/dev/null) || system=unknown
  case $system in
    Linux)
      if [[ -r /etc/os-release ]]; then
        while IFS='=' read -r key value; do
          value=${value#\"}
          value=${value%\"}
          case $key in
            ID) id=$value ;;
            VERSION_CODENAME) codename=$value ;;
            VERSION_ID) version=$value ;;
          esac
        done < /etc/os-release
      fi
      if [[ $id == debian && -r /etc/debian_version ]]; then
        IFS= read -r debian_version < /etc/debian_version || :
        [[ $debian_version == <->.<-> ]] && version=$debian_version
      fi
      label=${id:-linux}${codename:+-$codename}${version:+-$version}
      ;;
    FreeBSD)
      version=$(command freebsd-version 2>/dev/null) || version=$(command uname -r 2>/dev/null) || version=
      version=${version%%-*}
      label=freebsd${version:+-$version}
      ;;
    Darwin)
      version=$(command sw_vers -productVersion 2>/dev/null) || version=
      label=macos${version:+-$version}
      ;;
    *) label=${system:l} ;;
  esac
  label=${label//[^A-Za-z0-9._-]/?}
  now=$(command date '+%d.%m.%Y %H:%M' 2>/dev/null) || now='?'
  up=$(LC_ALL=C command uptime 2>/dev/null | command awk -F'(up |,)' 'NF>1 {gsub(/^ +| +$/, "", $2); print $2; exit}') || up=
  up=${up//[^A-Za-z0-9,: .-]/?}
  autoload -Uz colors
  colors
  local red=$fg[red] green=$fg[green] yellow=$fg[yellow] reset=$reset_color
  if [[ ${ZSH_CONSOLE_PALETTE:-0} == 1 ]]; then
    red=$fg_bold[red]
  fi
  print -r -- "${red}Host: ${green}${host:-?} ${red}[${yellow}${label}${red}], Zeit: ${green}${now}${red}, Up: ${green}${up:-?}${reset}"
  print -r -- "${red}Login: ${green}${login:-?}${red} (UID=$EUID), Shell: ${green}Zsh $ZSH_VERSION${red}, Size: ${green}${COLUMNS}x${LINES}${reset}"
}
