# Native completion for public zsh repository command interfaces.
(( $+functions[compdef] )) || return 0

_zsh_ext_forward() {
  local target=$1
  integer remove=$2
  shift 2
  local -a words=("$target" "$@" "${(@)words[$(( remove + 1 )),-1]}")
  local CURRENT=$(( CURRENT - remove + 1 + $# ))
  local curcontext=$curcontext
  if [[ ${_comps[${target:t}]:-} == _zsh_extensions ]]; then
    _zsh_extensions
  else
    _zsh_ext_safe_external
  fi
  return 0
}

_zsh_ext_safe_external() {
  local target=${words[1]:t}
  local -a specs
  case $target in
    psql)
      # Avoid _postgresql's __pgsql_* actions that may open DB connections.
      specs=( \
        '(1 -d --dbname)'{-d+,--dbname=}'[Database]:Database name or connection:' \
        '(-h --host)'{-h+,--host=}'[Host]:Host or socket directory:' \
        '(-p --port)'{-p+,--port=}'[Port]:Port:' \
        '(-U --username)'{-U+,--username=}'[User]:Database user:' \
        '*'{-f+,--file=}'[Execute SQL file]:SQL file:_files -g "*.sql"' \
        '*'{-c+,--command=}'[Run SQL command]:SQL command:' \
        '*'{-P+,--pset=}'[Set printing option]:NAME=VALUE:' \
        '*'{-v+,--set=,--variable=}'[Set variable]:NAME=VALUE:' \
        '(-X --no-psqlrc)'{-X,--no-psqlrc}'[Ignore startup file]' )
      [[ $PREFIX == -* ]] || specs+=(
        '(-d --dbname)1:Database name or connection:'
        '(-U --username)2:Database user:' )
      _arguments "${specs[@]}" ;;
    apt|apt-get|aptitude)
      _arguments '1:Action:(autoclean build-dep clean update upgrade dist-upgrade remove install purge autoremove)' \
        '*:Package or package manager arguments:' ;;
    pacman)
      if [[ $words[2] == -U ]]; then
        _arguments '1:Action:' '*:Local package:_files -g "*.pkg.tar.*"'
      else
        _arguments '1:Action:(-Syu -S -U -R -Rns -Fy)' '--asdeps[Install as dependency]' \
          '*:Package or package manager arguments:'
      fi ;;
    *) _message 'Enter arguments manually; unchecked vendor completers are disabled' ;;
  esac
  return 0
}

_zsh_ext_git_names() {
  local values
  local -a choices
  if [[ $1 == remote ]]; then
    values=$(command git --no-optional-locks remote 2>/dev/null)
  else
    values=$(command git --no-optional-locks for-each-ref --format='%(refname:short)' refs/heads 2>/dev/null)
  fi
  choices=("${(@f)values}")
  _describe "$2" choices
  _message "$2"
}

_zsh_extensions() {
  local command_name=${words[1]:t}
  local -a choices
  case $command_name in
    repo-open|repo-issues|repo-prs|repo-pr)
      choices=('--remote[Select Git remote]:Remote name:_zsh_ext_git_names remote Remote')
      [[ $command_name == repo-pr ]] && choices+=('--base[Target branch for pull request]:Branch:_zsh_ext_git_names branch Branch')
      _arguments "${choices[@]}" ;;
    mcd|packFolder) _arguments '1:Directory:_directories' ;;
    rd) _arguments '--[End of options]' '*:Directory:_directories' ;;
    rDir)
      if (( CURRENT == 2 )); then _directories
      elif (( CURRENT == 3 )); then _command_names
      else _zsh_ext_forward "$words[3]" 3; fi ;;
    chmodx)
      if (( CURRENT == 2 )); then _files; else _zsh_ext_forward "$words[2]" 2; fi ;;
    shebang) _arguments '1:Interpreter:_command_names' '2:New file:_files' ;;
    open_command)
      if [[ $PREFIX == *://* ]]; then _message 'URL'; else _files; fi ;;
    pack) _arguments '1:File or directory:_files' '2:Archive format:(tgz tar.gz tbz2 tar.bz2 tar.xz tar.zst tar gz gzip bz2 bzip2 xz zst zstd 7z 7zip)' ;;
    depack) _arguments '1:Archive:_files -g "*.(tar|tgz|tbz2|gz|bz2|xz|zst|zip|7z|rar|Z)"' ;;
    to-jpg|to-png|to-webp|to-avif)
      _arguments '--[End of options]' '*:Image:_files -g "(#i)*.(jpg|jpeg|png|webp|avif|heic|heif|tif|tiff|bmp|gif)"' ;;
    to-mp3|to-opus|to-aac|to-flac|to-alac)
      _arguments '--[End of options]' '*:Audio or video:_files -g "(#i)*.(wav|flac|mp3|opus|ogg|m4a|aac|aiff|aif|alac|wma|mp4|mkv|mov|webm|avi|m4v)"' ;;
    to-mp4|to-hevc|to-av1)
      _arguments '--[End of options]' '*:Video:_files -g "(#i)*.(mp4|mkv|mov|webm|avi|m4v|mpg|mpeg|ts|mts|m2ts)"' ;;
    imgresize)
      if (( CURRENT == 2 )); then
        choices=('4k:3840x2160' '2k:2560x1440' 'fullhd:1920x1080')
        _describe 'Size (or WIDTHxHEIGHT)' choices
      else
        _arguments '--[End of options]' '1:Size:' \
          '*:Image:_files -g "(#i)*.(jpg|jpeg|png|webp|avif|heic|heif|tif|tiff|bmp|gif)"'
      fi ;;
    pdfmerge) _arguments '*:PDF file:_files -g "(#i)*.pdf"' ;;
    pdfresize) _arguments '1:Input PDF:_files -g "(#i)*.pdf"' '2:Output PDF:_files -g "(#i)*.pdf"' '3:Resolution (1 to 9600 DPI):(72 96 150 300 600)' ;;
    dl) _arguments '1:Download URL:' '2:Target directory:_directories' ;;
    yt) _arguments '1:Video URL:' ;;
    findProcess) _arguments '1:Process pattern:' ;;
    urlencode|urldecode|omz_urldecode) _arguments '1:Text:' ;;
    omz_urlencode) _arguments '-r[Encode reserved characters]' '-m[Encode mark characters]' '-P[Encode spaces as percent]' '1:Text:' ;;
    _zsh_debian_apt|ins)
      case ${apt_pref:-apt-get} in
        apt|apt-get|aptitude)
          if [[ $command_name == ins ]]; then _zsh_ext_forward "${apt_pref:-apt-get}" 1 install
          else _zsh_ext_forward "${apt_pref:-apt-get}" 1; fi ;;
        *) _message 'apt_pref must be apt, apt-get, or aptitude' ;;
      esac ;;
    _zsh_debian_root)
      if (( CURRENT == 2 )); then _command_names; else _zsh_ext_forward "$words[2]" 2; fi ;;
    _zsh_pacman_root) _zsh_ext_forward pacman 1 ;;
    packagerestore) _arguments '1:Package list:_files' ;;
    packageinstall) _arguments '1:Package list:_files' '2:Mode:(single all)' ;;
    sql) _zsh_ext_forward psql 1 ;;
    ssh_agent_use) _arguments '1:Existing Unix socket:_files -g "*(=)"' ;;
    create-links.sh) _arguments '--apply[Create links instead of preview]' '--tmux[Also link tmux configuration]' '(-h --help)'{-h,--help}'[Show help]' ;;
    install-deps.sh) _arguments '(-h --help)'{-h,--help}'[Show package guidance]' ;;
    install-uberspace.zsh) _arguments '1:Action:(--check --apply --rollback --finalize)' ;;
    *) _message 'No parameters; invoke command without arguments' ;;
  esac
  return 0
}

compdef _zsh_extensions \
  repo-open repo-issues repo-prs repo-pr gpa mcd rd rDir chmodx shebang \
  open_command pack depack packFolder to-jpg to-png to-webp to-avif \
  to-mp3 to-opus to-aac to-flac to-alac to-mp4 to-hevc to-av1 imgresize \
  pdfmerge pdfresize dl yt findProcess urlencode urldecode bookmark hardwareinfo \
  zshbindings spectrum_ls spectrum_bls gpg_tty_refresh \
  _zsh_debian_apt _zsh_debian_root _zsh_pacman_root ins apt-date packagelist \
  packagerestore packageinstall sql ssh_agent_use \
  create-links.sh install-deps.sh install-uberspace.zsh
