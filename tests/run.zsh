#!/usr/bin/env zsh
# Run with: zsh -d -f tests/run.zsh. No user startup or Git configuration is read.
emulate -LR zsh
setopt err_exit no_unset pipe_fail
root=${0:A:h:h}
zsh_bin=${commands[zsh]}
work=$(mktemp -d "${TMPDIR:-/tmp}/zsh-run.XXXXXXXX")
trap '/bin/rm -rf -- "$work"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
# Keep ownership in the outer shell: fatal expansion errors can bypass zsh EXIT traps.
(
umask 077
mkdir -p "$work/home with spaces" "$work/tmp" "$work/repo with spaces" "$work/bin"
repo="$work/repo with spaces"
cp "$root"/{zshrc,zprofile,zlogout,create-links.sh,install-deps.sh,tmux.conf} "$repo/"
cp -R "$root/zshlib" "$repo/"
cp -R "$root/zshplugins" "$repo/"
cp -R "$root/zsh-syntax-highlighting" "$repo/"
home="$work/home with spaces"
export TEST_ROOT="$repo" TEST_WORK="$work"
# env -i excludes inherited startup, loader, locale and Git configuration knobs.
clean() {
  command env -i HOME="$home" ZDOTDIR="$home" TMPDIR="$work/tmp" \
    PATH=/usr/bin:/bin:/usr/sbin:/sbin LANG=C LC_ALL=C TERM=dumb \
    GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null \
    TEST_ROOT="$repo" TEST_WORK="$work" "$@"
}
integer passed=0 failed=0
check() {
  local label=$1
  shift
  if "$@" >"$work/output" 2>&1; then
    print -r -- "ok - $label"
    (( ++passed ))
  else
    # Do not copy command output or environment values into test reports.
    print -r -- "not ok - $label"
    (( ++failed ))
  fi
}
syntax() {
  local file
  for file in "$root"/{zshrc,zprofile,zlogout,create-links.sh} "$root"/zshlib/*.zsh "$root"/zshlib/completions/*.zsh(N) "$root"/zshplugins/*.zsh(N) "$root"/tests/*.zsh; do
    "$zsh_bin" -d -f -n "$file" || return
  done
  /bin/sh -n "$root/install-deps.sh"
}
check 'Syntax_AllShellFiles_Parse' syntax
check 'Startup_Noninteractive_NoModulesOrWrites' clean "$zsh_bin" -d -f -c '
  before=$PATH
  source "$TEST_ROOT/zshrc"
  source "$TEST_ROOT/zlogout"
  [[ $PATH == $before && $LANG == C && $LC_ALL == C ]] || exit 1
  (( ! $+functions[pack] )) || exit 1
  files=( "$HOME"/*(ND) )
  (( ${#files} == 0 ))
'
mkdir -p "$home/.zshlib"
print -r -- 'print touched > "$HOME/legacy-marker"' > "$home/.zshlib/legacy.zsh"
print -r -- 'print touched > "$HOME/unlisted-marker"' > "$repo/zshlib/unlisted.zsh"
check 'Startup_Interactive_AllowlistAndEnvironment' clean "$zsh_bin" -d -f -i -c '
  initial=("$path[@]")
  source "$TEST_ROOT/zprofile"
  source "$TEST_ROOT/zshrc"
  [[ $LANG == C && $LC_ALL == C && ! -e $HOME/legacy-marker && ! -e $HOME/unlisted-marker ]] || exit 1
  [[ "${(j.:.)path[1,${#initial}]}" == "${(j.:.)initial}" ]] || exit 1
  (( $+functions[pack] && $+functions[mcd] && $+functions[git_current_branch] ))
'
print -r -- 'typeset -g SELECTED_PLUGIN=loaded' > "$repo/zshplugins/local.plugin.zsh"
print -r -- 'print touched > "$HOME/outside-marker"' > "$work/outside.zsh"
ln -s "$work/outside.zsh" "$repo/zshplugins/escape.zsh"
check 'Startup_ModulesDisabled_ExplicitOptOut' clean "$zsh_bin" -d -f -i -c '
  export ZSH_PUBLIC_DISABLE_MODULES=git.zsh:packer.zsh
  source "$TEST_ROOT/zshrc"
  (( ! $+functions[pack] && ! $+functions[git_current_branch] && $+functions[mcd] ))
'
# The XDG entry explicitly selects an independently checked-out add-on.
addon="$work/addon checkout"
mkdir -p "$addon" "$work/config with spaces/zsh" "$work/relative config/zsh" "$work/dangling/zsh"
cat > "$addon/entry.zsh" <<'ADDON'
case $1 in
  login|logout) ;;
  pre)
    [[ $ZSH_PUBLIC_ROOT == "$TEST_ROOT" ]] && (( ! $+functions[pack] )) || return 91
    ;;
  post) (( $+functions[pack] )) || return 92 ;;
  *) return 93 ;;
esac
print -r -- "$1" >> "$TEST_WORK/addon-phases"
ADDON
ln -s "$addon/entry.zsh" "$work/config with spaces/zsh/local.zsh"
ln -s "$addon/entry.zsh" "$work/relative config/zsh/local.zsh"
ln -s "$addon/missing.zsh" "$work/dangling/zsh/local.zsh"
# A user-namespace may project root-owned /tmp to the overflow UID. Only
# adapt that single metadata field in a test subprocess, never path or mode.
cat > "$work/addon-stat-fixture.zsh" <<'STAT_FIXTURE'
integer _fixture_project_tmp_uid=0
if [[ $TEST_WORK == /tmp/* && -d /tmp ]]; then
  zmodload -F zsh/stat b:zstat || return 1
  typeset -A _fixture_tmp_info
  zstat -H _fixture_tmp_info -- /tmp || return 1
  if (( _fixture_tmp_info[uid] == 65534 && (_fixture_tmp_info[mode] & 8#1000) )); then
    _fixture_project_tmp_uid=1
  fi
  unset _fixture_tmp_info
fi
if (( _fixture_project_tmp_uid )) || [[ -n ${ZSH_TEST_FORCE_GID_PATH:-} ]]; then
  builtin() {
    local out_name=$3 rc
    disable -f builtin
    builtin "$@"
    rc=$?
    enable -f builtin
    (( rc == 0 )) || return $rc
    [[ $1 == zstat && $2 == -H ]] || return 0
    if (( ${_fixture_project_tmp_uid:-0} )) && [[ $argv[-1] == /tmp ]]; then
      local -A metadata
      metadata=("${(@kvP)out_name}")
      metadata[uid]=0
      set -A "$out_name" "${(@kv)metadata}"
    elif [[ -n ${ZSH_TEST_FORCE_GID_PATH:-} && $argv[-1] == $ZSH_TEST_FORCE_GID_PATH ]]; then
      local -A metadata
      metadata=("${(@kvP)out_name}")
      metadata[gid]=0
      set -A "$out_name" "${(@kv)metadata}"
    fi
  }
fi
return 0
STAT_FIXTURE
check 'Addon_AbsoluteXdgSymlink_AllPhasesInOrder' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_WORK/addon-stat-fixture.zsh" || exit 1
  export XDG_CONFIG_HOME="$TEST_WORK/config with spaces"
  source "$TEST_ROOT/zprofile" || exit 1
  source "$TEST_ROOT/zshrc" || exit 1
  source "$TEST_ROOT/zlogout" || exit 1
  expected=$(printf "%s\n" login pre post logout)
  [[ -f $TEST_WORK/addon-phases && $(<"$TEST_WORK/addon-phases") == "$expected" ]]
'
check 'Addon_UnsetXdg_UsesHomeConfig' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_WORK/addon-stat-fixture.zsh" || exit 1
  mkdir -p "$HOME/.config/zsh"
  ln -s "$TEST_WORK/addon checkout/entry.zsh" "$HOME/.config/zsh/local.zsh" || exit 1
  rm -f "$TEST_WORK/addon-phases"
  source "$TEST_ROOT/zshrc" || exit 1
  expected=$(printf "%s\n" pre post)
  [[ -f $TEST_WORK/addon-phases && $(<"$TEST_WORK/addon-phases") == "$expected" ]]
'
rm -f "$home/.config/zsh/local.zsh" "$work/addon-phases"
check 'Addon_RelativeXdg_DoesNotSourceFromCwd' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_WORK/addon-stat-fixture.zsh" || exit 1
  cd "$TEST_WORK" || exit 1
  export XDG_CONFIG_HOME="relative config"
  source "$TEST_ROOT/zshrc" || exit 1
  (( $+functions[pack] )) && [[ ! -e $TEST_WORK/addon-phases ]]
'
check 'Addon_DanglingLink_StartsNormally' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_WORK/addon-stat-fixture.zsh" || exit 1
  export XDG_CONFIG_HOME="$TEST_WORK/dangling"
  source "$TEST_ROOT/zshrc" || exit 1
  (( $+functions[pack] )) && [[ ! -e $TEST_WORK/addon-phases ]]
'
check 'Addon_DisabledExplicitly_SkipsConfiguredEntry' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_WORK/addon-stat-fixture.zsh" || exit 1
  export XDG_CONFIG_HOME="$TEST_WORK/config with spaces" ZSH_LOCAL_ENABLE=0
  source "$TEST_ROOT/zprofile" || exit 1
  source "$TEST_ROOT/zshrc" || exit 1
  source "$TEST_ROOT/zlogout" || exit 1
  (( $+functions[pack] )) && [[ ! -e $TEST_WORK/addon-phases ]]
'
check 'Addon_SharedGroupWritableTarget_DoesNotSource' clean "$zsh_bin" -d -f -i -c '
  export ZSH_TEST_FORCE_GID_PATH="$TEST_WORK/addon checkout/entry.zsh"
  source "$TEST_WORK/addon-stat-fixture.zsh" || exit 1
  export XDG_CONFIG_HOME="$TEST_WORK/config with spaces"
  chmod g+w "$TEST_WORK/addon checkout/entry.zsh" || exit 1
  source "$TEST_ROOT/zshrc" || exit 1
  (( $+functions[pack] )) && [[ ! -e $TEST_WORK/addon-phases ]]
'
chmod g-w "$addon/entry.zsh"
check 'Addon_SharedGroupWritableEntryAncestor_DoesNotSource' clean "$zsh_bin" -d -f -i -c '
  export ZSH_TEST_FORCE_GID_PATH="$TEST_WORK/config with spaces"
  source "$TEST_WORK/addon-stat-fixture.zsh" || exit 1
  export XDG_CONFIG_HOME="$TEST_WORK/config with spaces"
  chmod g+w "$XDG_CONFIG_HOME" || exit 1
  source "$TEST_ROOT/zshrc" || exit 1
  (( $+functions[pack] )) && [[ ! -e $TEST_WORK/addon-phases ]]
'
chmod g-w "$work/config with spaces"
check 'Addon_WorldWritableEntryAncestor_DoesNotSource' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_WORK/addon-stat-fixture.zsh" || exit 1
  export XDG_CONFIG_HOME="$TEST_WORK/config with spaces"
  chmod o+w "$XDG_CONFIG_HOME" || exit 1
  source "$TEST_ROOT/zshrc" || exit 1
  (( $+functions[pack] )) && [[ ! -e $TEST_WORK/addon-phases ]]
'
chmod o-w "$work/config with spaces"
mkdir -m 0700 -p "$work/zsh-local.git"
cat > "$work/zsh-local.git/local.zsh" <<'AUTOLINK_ADDON'
print -r -- "$1" >> "$TEST_WORK/autolink-phases"
AUTOLINK_ADDON
cat > "$work/zsh-local.git/create-links.sh" <<'AUTOLINK_INSTALLER'
#!/usr/bin/env zsh
emulate -LR zsh
setopt err_exit no_unset
[[ ${1:-} == --apply ]] || exit 2
mkdir -p -- "$XDG_CONFIG_HOME/zsh"
ln -s -- "${0:A:h}/local.zsh" "$XDG_CONFIG_HOME/zsh/local.zsh"
AUTOLINK_INSTALLER
chmod 0700 "$work/zsh-local.git/create-links.sh"
check 'Addon_AutoLinkSibling_ActivatesWhenMissing' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_WORK/addon-stat-fixture.zsh" || exit 1
  export XDG_CONFIG_HOME="$TEST_WORK/autolink-xdg"
  rm -f "$TEST_WORK/autolink-phases"
  source "$TEST_ROOT/zshrc" || exit 1
  link=$XDG_CONFIG_HOME/zsh/local.zsh
  [[ -L $link && ${link:A} == $TEST_WORK/zsh-local.git/local.zsh ]] || exit 1
  expected=$(printf "%s\n" pre post)
  [[ -f $TEST_WORK/autolink-phases && $(<"$TEST_WORK/autolink-phases") == "$expected" ]]
'
check 'Addon_AutoLinkSibling_RespectsOptOutAndUntrusted' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_WORK/addon-stat-fixture.zsh" || exit 1
  rm -f "$TEST_WORK/autolink-phases"
  ZSH_LOCAL_ENABLE=0 XDG_CONFIG_HOME="$TEST_WORK/autolink-optout-1" source "$TEST_ROOT/zshrc" || exit 1
  [[ ! -e $TEST_WORK/autolink-optout-1 && ! -e $TEST_WORK/autolink-phases ]] || exit 1
  ZSH_PRIVATE_ENABLE=0 XDG_CONFIG_HOME="$TEST_WORK/autolink-optout-2" source "$TEST_ROOT/zshrc" || exit 1
  [[ ! -e $TEST_WORK/autolink-optout-2 && ! -e $TEST_WORK/autolink-phases ]] || exit 1
  ZSH_LOCAL_AUTO_LINK=0 XDG_CONFIG_HOME="$TEST_WORK/autolink-optout-3" source "$TEST_ROOT/zshrc" || exit 1
  [[ ! -e $TEST_WORK/autolink-optout-3 && ! -e $TEST_WORK/autolink-phases ]] || exit 1
  chmod o+w "$TEST_WORK/zsh-local.git" || exit 1
  XDG_CONFIG_HOME="$TEST_WORK/autolink-untrusted" source "$TEST_ROOT/zshrc" || exit 1
  chmod o-w "$TEST_WORK/zsh-local.git" || exit 1
  [[ ! -e $TEST_WORK/autolink-untrusted && ! -e $TEST_WORK/autolink-phases ]]
'
command rm -rf -- "$work/zsh-local.git"
mkdir -p "$work/failing/zsh"
printf '%s\n' 'print -r -- "$1" >> "$TEST_WORK/addon-phases"' 'return 37' \
  > "$work/failing/zsh/local.zsh"
check 'Addon_NonzeroReturn_PublicModulesAndLaterPhasesContinue' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_WORK/addon-stat-fixture.zsh" || exit 1
  export XDG_CONFIG_HOME="$TEST_WORK/failing"
  setopt err_exit
  source "$TEST_ROOT/zprofile"
  source "$TEST_ROOT/zshrc"
  source "$TEST_ROOT/zlogout"
  (( $+functions[pack] )) || exit 1
  expected=$(printf "%s\n" login pre post logout)
  [[ -f $TEST_WORK/addon-phases && $(<"$TEST_WORK/addon-phases") == "$expected" ]]
'
check 'Startup_Plugins_DefaultOffSelectedOnly' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_ROOT/zshrc"
  (( ! $+SELECTED_PLUGIN )) || exit 1
  export ZSH_PUBLIC_PLUGINS=local.plugin.zsh
  source "$TEST_ROOT/zshrc"
  [[ $SELECTED_PLUGIN == loaded ]]
'
check 'Startup_Plugins_RejectTraversalAndSymlinkEscape' clean "$zsh_bin" -d -f -i -c '
  export ZSH_PUBLIC_PLUGINS=escape.zsh:../../outside.zsh
  source "$TEST_ROOT/zshrc"
  [[ ! -e $HOME/outside-marker ]]
'
check 'Startup_NewModules_ExplicitlyLoadedOnce' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_ROOT/zshrc"
  (( $+functions[imgresize] && $+functions[repo-open] && $+functions[spectrum_ls] )) || exit 1
  functions[imgresize]="return 37"
  functions[repo-open]="return 38"
  functions[spectrum_ls]="return 39"
  saved=( "$functions[imgresize]" "$functions[repo-open]" "$functions[spectrum_ls]" )
  source "$TEST_ROOT/zshrc"
  [[ $functions[imgresize] == "$saved[1]" && $functions[repo-open] == "$saved[2]" && $functions[spectrum_ls] == "$saved[3]" ]]
'
check 'Startup_NewModules_DisabledWithoutThemeDependency' clean "$zsh_bin" -d -f -i -c '
  export ZSH_PUBLIC_DISABLE_MODULES=media.zsh:repo.zsh:theme-and-appearance.zsh
  source "$TEST_ROOT/zshrc"
  (( ! $+functions[imgresize] && ! $+functions[repo-open] && $+functions[spectrum_ls] )) || exit 1
  spectrum_ls >/dev/null || exit
  spectrum_bls >/dev/null
'
check 'Startup_SpectrumDisabled_ExplicitOptOut' clean "$zsh_bin" -d -f -i -c '
  export ZSH_PUBLIC_DISABLE_MODULES=spectrum.zsh
  source "$TEST_ROOT/zshrc"
  (( ! $+functions[spectrum_ls] && ! $+functions[spectrum_bls] ))
'
check 'Completion_Default_Initialized' clean "$zsh_bin" -d -f -i -c '
  source "$TEST_ROOT/zshrc"
  (( $+functions[compdef] && $+functions[_main_complete] ))
'
check 'Completion_Disabled_NotInitialized' clean "$zsh_bin" -d -f -i -c '
  export ZSH_PUBLIC_DISABLE_MODULES=completion.zsh
  source "$TEST_ROOT/zshrc"
  (( ! $+functions[compdef] && ! $+functions[_main_complete] ))
'
check 'Startup_CoreModuleSymlink_RejectOutsideFile' clean "$zsh_bin" -d -f -i -c '
  fixture="$TEST_WORK/symlink module"
  mkdir -p "$fixture/zshlib"
  cp "$TEST_ROOT/zshrc" "$fixture/zshrc"
  ln -s "$TEST_WORK/outside.zsh" "$fixture/zshlib/functions.zsh"
  source "$fixture/zshrc"
  [[ ! -e $HOME/outside-marker ]]
'
check 'Startup_CoreDirectorySymlink_RejectOutsideTree' clean "$zsh_bin" -d -f -i -c '
  fixture="$TEST_WORK/symlink directory"
  mkdir -p "$fixture" "$TEST_WORK/outside modules"
  cp "$TEST_ROOT/zshrc" "$fixture/zshrc"
  cp "$TEST_WORK/outside.zsh" "$TEST_WORK/outside modules/functions.zsh"
  cp "$TEST_WORK/outside.zsh" "$TEST_WORK/outside modules/local-addon.zsh"
  ln -s "$TEST_WORK/outside modules" "$fixture/zshlib"
  source "$fixture/zshrc"
  [[ ! -e $HOME/outside-marker ]]
'
check 'Installer_Preview_NoLinks' clean "$zsh_bin" -d -f -c '
  "$commands[zsh]" -d -f "$TEST_ROOT/create-links.sh" || exit
  [[ ! -e $HOME/.zshrc && ! -L $HOME/.zshrc && ! -e $HOME/.tmux.conf ]]
'
check 'Installer_ApplySpaces_Idempotent' clean "$zsh_bin" -d -f -c '
  for attempt in 1 2; do
    "$commands[zsh]" -d -f "$TEST_ROOT/create-links.sh" --apply --tmux || exit
  done
  for file in zshrc zprofile zlogout; do
    target=$HOME/.$file
    [[ -L $target && ${target:A} == $TEST_ROOT/$file ]] || exit 1
  done
  [[ -L $HOME/.tmux.conf ]] || exit 1
'
check 'Startup_InstalledSymlink_ResolvesRepository' clean "$zsh_bin" -d -f -i -c '
  source "$HOME/.zshrc"
  [[ $ZSH_PUBLIC_ROOT == $TEST_ROOT ]] && (( $+functions[pack] ))
'
check 'Installer_Conflicts_NoPartialInstall' clean "$zsh_bin" -d -f -c '
  export ZDOTDIR="$TEST_WORK/conflict"
  mkdir "$ZDOTDIR"
  print -r -- preserved > "$ZDOTDIR/.zlogout"
  "$commands[zsh]" -d -f "$TEST_ROOT/create-links.sh" --apply && exit 1
  [[ $(<"$ZDOTDIR/.zlogout") == preserved && ! -e $ZDOTDIR/.zshrc && ! -L $ZDOTDIR/.zshrc ]] || exit 1
  rm "$ZDOTDIR/.zlogout"
  ln -s "$ZDOTDIR/missing" "$ZDOTDIR/.zprofile"
  "$commands[zsh]" -d -f "$TEST_ROOT/create-links.sh" --apply && exit 1
  [[ -L $ZDOTDIR/.zprofile && ! -e $ZDOTDIR/.zshrc && ! -L $ZDOTDIR/.zshrc ]]
'
check 'Installer_TargetDirectoryRace_NoNestedLink' clean "$zsh_bin" -d -f -c '
  export ZDOTDIR="$TEST_WORK/race-home"
  mkdir -p "$ZDOTDIR" "$TEST_WORK/race-bin"
  real_python=$commands[python3]
  print -rl -- "#!/bin/sh" "mkdir -- \"\$3\" || exit 98" \
    "exec ${(q)real_python} \"\$@\"" > "$TEST_WORK/race-bin/python3"
  chmod +x "$TEST_WORK/race-bin/python3"
  path=("$TEST_WORK/race-bin" $path)
  "$commands[zsh]" -d -f "$TEST_ROOT/create-links.sh" --apply && exit 1
  [[ -d $ZDOTDIR/.zshrc && ! -L $ZDOTDIR/.zshrc ]] || exit 1
  children=( "$ZDOTDIR/.zshrc"/*(ND) )
  (( ${#children} == 0 )) || exit 1
  [[ ! -e $ZDOTDIR/.zprofile && ! -L $ZDOTDIR/.zprofile ]]
'
check 'Archives_FailedCommands_PreserveFailureAndDirectory' clean "$zsh_bin" -d -f -c '
  source "$TEST_ROOT/zshlib/packer.zsh"
  mkdir -p "$TEST_WORK/archive case/folder" "$TEST_WORK/failing-bin"
  cd "$TEST_WORK/archive case"
  print data > sample.tar
  print "#!/bin/sh\nexit 37" > "$TEST_WORK/failing-bin/tar"
  chmod +x "$TEST_WORK/failing-bin/tar"
  path=("$TEST_WORK/failing-bin" $path)
  initial=$PWD
  pack folder tar; result=$?
  (( result == 37 )) || exit 1
  depack sample.tar; result=$?
  (( result == 37 )) || exit 1
  packFolder folder; result=$?
  (( result == 37 )) && [[ $PWD == $initial ]]
'
check 'Archives_RealTar_RoundTripWithSpaces' clean "$zsh_bin" -d -f -c '
  source "$TEST_ROOT/zshlib/packer.zsh"
  mkdir -p "$TEST_WORK/round trip/source folder"
  cd "$TEST_WORK/round trip"
  print data > "source folder/file name"
  pack "source folder" tar || exit
  mkdir extract
  cd extract
  depack "../source folder.tar" || exit
  [[ $(<"file name") == data ]]
'
check 'Directories_FdMissingWithFdfind_AliasOnlyForFallback' clean "$zsh_bin" -d -f -c '
  mkdir -p "$TEST_WORK/fd-bin"
  print -rl -- "#!/bin/sh" "exit 0" > "$TEST_WORK/fd-bin/fdfind"
  chmod +x "$TEST_WORK/fd-bin/fdfind"
  path=("$TEST_WORK/fd-bin")
  source "$TEST_ROOT/zshlib/directories.zsh"
  [[ ${aliases[fd]-} == fdfind ]] || exit 1
  unalias fd
  print -rl -- "#!/bin/sh" "exit 0" > "$TEST_WORK/fd-bin/fd"
  /bin/chmod +x "$TEST_WORK/fd-bin/fd"
  rehash
  source "$TEST_ROOT/zshlib/directories.zsh"
  (( $+commands[fd] && ! $+aliases[fd] ))
'
mkdir -p "$work/yazi-bin" "$work/yazi destination"
cat > "$work/yazi-bin/yazi" <<'YAZI'
#!/bin/sh
test "$1" = '--fixture' || exit 91
case $2 in
  --cwd-file=*) file=${2#--cwd-file=} ;;
  *) exit 92 ;;
esac
printf '%s' "$YAZI_REPORT" > "$file" || exit 93
exit "$YAZI_RESULT"
YAZI
chmod +x "$work/yazi-bin/yazi"
check 'Directories_Yazi_ChangesOnlyOnSuccessAndCleansTemporaryFile' clean "$zsh_bin" -d -f -c '
  source "$TEST_ROOT/zshlib/functions.zsh"
  path=("$TEST_WORK/yazi-bin" $path)
  cd "$TEST_WORK" || exit 1
  export YAZI_REPORT="$TEST_WORK/yazi destination" YAZI_RESULT=37
  y --fixture
  [[ $? == 37 && $PWD == "$TEST_WORK" ]] || exit 1
  YAZI_RESULT=0 YAZI_REPORT="yazi destination" y --fixture || exit 1
  [[ $PWD == "$TEST_WORK" ]] || exit 1
  YAZI_RESULT=0 y --fixture || exit 1
  [[ $PWD == "$YAZI_REPORT" ]] || exit 1
  leftovers=("$TMPDIR"/yazi-cwd.*(N))
  (( ${#leftovers} == 0 ))
'
check 'Directories_Mcd_SpacesAndFailure' clean "$zsh_bin" -d -f -c '
  source "$TEST_ROOT/zshlib/directories.zsh"
  mcd "$TEST_WORK/new directory" || exit
  [[ $PWD == "$TEST_WORK/new directory" ]] || exit 1
  initial=$PWD
  print data > existing
  mcd existing/child && exit 1
  [[ $PWD == $initial ]]
'
check 'Helpers_RDir_ArgumentsFailureAndCwd' clean "$zsh_bin" -d -f -c '
  source "$TEST_ROOT/zshlib/functions.zsh"
  mkdir -p "$TEST_WORK/children/one child" "$TEST_WORK/children/second"
  initial=$PWD
  rDir "$TEST_WORK/children" /bin/sh -c '\''printf "%s" "$1" > marker'\'' sh "two words" || exit
  [[ $(<"$TEST_WORK/children/one child/marker") == "two words" ]] || exit 1
  [[ $(<"$TEST_WORK/children/second/marker") == "two words" ]] || exit 1
  rDir "$TEST_WORK/children" /bin/sh -c "exit 29"; result=$?
  (( result == 29 )) && [[ $PWD == $initial ]]
'
# These are dispatch tests with uname stubs, not native tests of other systems.
check 'Dependencies_PlatformStubs_GuidanceOnly' clean "$zsh_bin" -d -f -c '
  mkdir -p "$TEST_WORK/platform-bin"
  print "#!/bin/sh\nprintf '\''%s\\n'\'' \"\$TEST_SYSTEM\"" > "$TEST_WORK/platform-bin/uname"
  chmod +x "$TEST_WORK/platform-bin/uname"
  for tool in sudo apt-get pacman pkg brew; do
    print "#!/bin/sh\nexit 99" > "$TEST_WORK/platform-bin/$tool"
    chmod +x "$TEST_WORK/platform-bin/$tool"
  done
  export PATH="$TEST_WORK/platform-bin:$PATH"
  for system in Linux FreeBSD Darwin CYGWIN_NT Unknown; do
    output=$(TEST_SYSTEM=$system /bin/sh "$TEST_ROOT/install-deps.sh") || exit
    case $system in
      Linux) [[ $output == *apt-get* && $output == *pacman* ]] || exit 1 ;;
      FreeBSD) [[ $output == *pkg\ install* ]] || exit 1 ;;
      Darwin) [[ $output == *brew\ install* ]] || exit 1 ;;
      CYGWIN_NT) [[ $output == *Cygwin\ setup* ]] || exit 1 ;;
      Unknown) [[ $output == *system\ package\ manager* ]] || exit 1 ;;
    esac
  done
'
source "$root/tests/plugins.zsh"
check 'ConsolePalette_DetectionAndLsColors' clean "$zsh_bin" -d -f -c '
  source "$TEST_ROOT/zshlib/console-palette.zsh"
  TERM=linux _zsh_console_palette_detect /dev/tty1 linux-gnu || exit 1
  TERM=linux SSH_CONNECTION="1 2 3 4" _zsh_console_palette_detect /dev/tty1 linux-gnu && exit 1
  TERM=linux DISPLAY=:0 _zsh_console_palette_detect /dev/tty1 linux-gnu && exit 1
  ZSH_CONSOLE_PALETTE=1
  LS_COLORS="di=01;34:ln=01;36"
  _zsh_console_palette_ls_colors
  [[ $LS_COLORS == "di=01;36:ln=01;36" ]]
'
mkdir -p "$work/tmux-stub"
cat > "$work/tmux-stub/tmux" <<'TMUX_STUB'
#!/bin/sh
printf '%s\n' "$*" >> "${TEST_WORK}/tmux-calls"
if [ "$1" = "has-session" ]; then
  [ "${TEST_TMUX_HAS_SESSION:-0}" = "1" ] && exit 0
  exit 1
fi
exit "${TEST_TMUX_EXIT:-0}"
TMUX_STUB
chmod +x "$work/tmux-stub/tmux"
check 'TmuxSshAutostart_RespectsSshAndOptOut' clean "$zsh_bin" -d -f -c '
  export PATH="$TEST_WORK/tmux-stub:$PATH"
  export TERM=xterm USER=acct
  rm -f "$TEST_WORK/tmux-calls" "$TEST_WORK/after-autostart"
  python3 -c '\''
import os, pty, subprocess, sys
script = sys.argv[1]
after_marker = os.environ["TEST_WORK"] + "/after-autostart"
calls_file = os.environ["TEST_WORK"] + "/tmux-calls"
def run_with_pty(extra_env):
    if os.path.exists(after_marker):
        os.unlink(after_marker)
    master, slave = pty.openpty()
    env = dict(os.environ, **extra_env)
    p = subprocess.Popen(
        ["/usr/bin/zsh", "-d", "-f", "-i", "-c",
         f"source \"{script}\"; _zsh_tmux_ssh_autostart; print -r -- after > \"{after_marker}\""],
        stdin=slave, stdout=slave, stderr=slave, env=env, close_fds=True
    )
    os.close(slave)
    rc = p.wait(timeout=10)
    os.close(master)
    assert rc == 0, f"rc={rc}"
run_with_pty({})
assert os.path.exists(after_marker)
assert not os.path.exists(calls_file)
run_with_pty({"SSH_CONNECTION": "1.2.3.4 1 5.6.7.8 22", "ZSH_ENABLE_TMUX_AUTOSTART": "0"})
assert os.path.exists(after_marker)
assert not os.path.exists(calls_file)
run_with_pty({"SSH_CONNECTION": "1.2.3.4 1 5.6.7.8 22", "ZSH_TMUX_SSH_MIN_SECONDS": "0"})
assert not os.path.exists(after_marker), "autostart did not end the login after tmux"
with open(calls_file) as f:
    calls = f.read().splitlines()
assert calls == ["has-session -t main", "-2 new-session -s main"], f"calls={calls}"
os.unlink(calls_file)
run_with_pty({"SSH_CONNECTION": "1.2.3.4 1 5.6.7.8 22", "ZSH_TMUX_SSH_MIN_SECONDS": "0", "TEST_TMUX_HAS_SESSION": "1"})
assert not os.path.exists(after_marker), "autostart attach did not end the login after tmux"
with open(calls_file) as f:
    calls = f.read().splitlines()
assert calls == ["has-session -t main", "-2 attach-session -t main"], f"calls={calls}"
os.unlink(calls_file)
run_with_pty({"SSH_CONNECTION": "1.2.3.4 1 5.6.7.8 22", "ZSH_TMUX_SSH_MIN_SECONDS": "0", "TEST_TMUX_HAS_SESSION": "1", "ZSH_TMUX_SSH_SESSION": "acct"})
assert not os.path.exists(after_marker), "autostart custom attach did not end the login after tmux"
with open(calls_file) as f:
    calls = f.read().splitlines()
assert calls == ["has-session -t acct", "-2 attach-session -t acct"], f"calls={calls}"
run_with_pty({"SSH_CONNECTION": "1.2.3.4 1 5.6.7.8 22"})
assert os.path.exists(after_marker), "immediately ending tmux locked the login out"
run_with_pty({"SSH_CONNECTION": "1.2.3.4 1 5.6.7.8 22", "ZSH_TMUX_SSH_MIN_SECONDS": "0", "TEST_TMUX_EXIT": "1"})
assert os.path.exists(after_marker), "failing tmux locked the login out"
'\'' "$TEST_ROOT/zshlib/90-tmux-ssh-autostart.zsh"
'
check 'PublicCompletions_ExtensionsLoaded' clean "$zsh_bin" -d -f -i -c '
  export TERM=xterm
  source "$TEST_ROOT/zshrc" || exit 1
  (( $+functions[_zsh_extensions] )) || exit 1
  [[ ${_comps[pack]:-} == _zsh_extensions && ${_comps[sql]:-} == _zsh_extensions ]]
'
print -r -- "$passed passed; $failed failed"
(( failed == 0 ))
)
