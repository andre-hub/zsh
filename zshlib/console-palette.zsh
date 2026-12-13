# Konsolen-Palette: Textkonsole ohne X11/Wayland (Linux-Framebuffer-Konsole,
# FreeBSD-Konsole) einschliesslich tmux auf einer solchen Konsole.
#
# Anlass (Benutzervorgabe 2026-11-29): Auf der nackten Konsole sind Teile der
# Ausgabe schlecht lesbar, im grafischen Terminal (z. B. xfce-terminal) nicht.
# Ursachen sind keine Fehler der Programme, sondern drei Abweichungen der
# Konsole:
#   1. Die Konsole kennt 8/16 Farben mit VGA-Palette: Blau ist dort #0000AA
#      und auf schwarzem Grund kaum zu lesen. Grafische Terminals hellen Blau
#      auf, die Konsole nicht.
#   2. COLORTERM=truecolor (exports.zsh, fuer tmux gedacht) behauptet der
#      Konsole 24 Bit Farbtiefe. Programme waehlen daraufhin True-Color-Paletten,
#      die die Konsole auf 16 Farben herabrechnet.
#   3. Programme nutzen dieselben ANSI-Farben wie im grafischen Terminal
#      (ls: Verzeichnisse 01;34, Syntax-Hervorhebung: Globbing/Verlauf in blau),
#      was auf der Konsole in dunklem Blau endet.
#
# Was hier passiert, wenn eine lokale Konsolensitzung erkannt wird:
#   - COLORTERM wird nicht exportiert (die Konsole ist kein True-Color-Terminal).
#   - ZSH_CONSOLE_PALETTE=1: Prompt und Anmeldetext nehmen Cyan statt Blau
#     (theme-and-appearance.zsh, login-intro.zsh).
#   - ls-Farben: Blau (34) wird in LS_COLORS zu Cyan (36)
#     (_zsh_console_palette_ls_colors, aufgerufen nach `dircolors`).
#   - zsh-syntax-highlighting: Globbing und Verlaufserweiterung Cyan statt Blau,
#     Kommentare Cyan statt "schwarz, fett" (auf der Konsole oft unsichtbar).
#     Eigene Vorgaben in ZSH_HIGHLIGHT_STYLES bleiben unangetastet.
# Nicht erkannt werden kann, was ausserhalb der Shell laeuft (Ausgaben von
# Programmen mit eigenen Farbwahlmenues, less, man). Dafuer hilft nur eine
# andere Konsolen-Palette selbst (Linux: setvtrgb, FreeBSD: vidcontrol), was
# Root-Rechte braucht und nicht Teil dieser Shell-Konfiguration ist.
#
# Erkennung: lokale virtuelle Linux-/FreeBSD-Konsole ohne SSH und Desktop.
# In tmux zaehlt das Terminal des Clients, nicht das Pseudoterminal des Panes. Eine SSH-Sitzung zaehlt nie als Konsole: Ob der
# Gegenstelle ein Display fehlt, sagt nichts ueber das dortige Terminal aus
# (headless-Server mit grafischem Client sind der Normalfall).
#   ZSH_CONSOLE_FORCE_CONSOLE=1  Palette erzwingen (z. B. Serial-Konsole)
#   ZSH_CONSOLE_FORCE_CONSOLE=0  Palette abschalten

typeset -g ZSH_CONSOLE_PALETTE=0

_zsh_console_palette_detect() {
  emulate -L zsh
  local terminal=${1:-${TTY:-}} mux_tty
  case ${ZSH_CONSOLE_FORCE_CONSOLE:-} in
    1) return 0 ;;
    0) return 1 ;;
  esac
  [[ -n ${DISPLAY:-} || -n ${WAYLAND_DISPLAY:-} ]] && return 1
  [[ -n ${SSH_CONNECTION:-} || -n ${SSH_TTY:-} || -n ${SSH_CLIENT:-} || -n ${SSH2_CLIENT:-} ]] && return 1
  [[ -n ${INSIDE_EMACS:-} || -n ${EMACS:-} || ${TERM:-dumb} == dumb ]] && return 1
  if [[ -n ${TMUX:-} ]]; then
    mux_tty=$(command tmux display-message -p '#{client_tty}' 2>/dev/null) || return 1
    [[ -n $mux_tty ]] || return 1
    terminal=$mux_tty
  fi
  case ${2:-$OSTYPE} in
    linux*) [[ $terminal == /dev/tty<-> ]] ;;
    freebsd*) [[ $terminal == /dev/ttyv[0-9a-f] ]] ;;
    *) return 1 ;;
  esac
}

_zsh_console_palette_apply() {
  typeset -g ZSH_CONSOLE_PALETTE=1
  unset COLORTERM
  typeset -gA ZSH_HIGHLIGHT_STYLES
  : ${ZSH_HIGHLIGHT_STYLES[globbing]=fg=cyan}
  : ${ZSH_HIGHLIGHT_STYLES[history-expansion]=fg=cyan}
  : ${ZSH_HIGHLIGHT_STYLES[comment]=fg=cyan}
}

if [[ -o interactive && -t 0 ]] && _zsh_console_palette_detect; then
  _zsh_console_palette_apply
fi

# _zsh_console_palette_detect: liest nur die Umgebung (ohne Terminalpruefung,
# die der Aufrufer macht), damit ohne Terminal testbar.
# _zsh_console_palette_ls_colors: ersetzt in LS_COLORS Blau (34) durch Cyan
# (36), nur auf der Konsole. Ohne LS_COLORS oder ohne Konsole: nichts zu tun.
_zsh_console_palette_ls_colors() {
  emulate -L zsh
  [[ -n ${LS_COLORS:-} && $ZSH_CONSOLE_PALETTE == 1 ]] || return 0
  [[ $LS_COLORS != *\\:* ]] || return 0
  local entry name value code
  local -a entries=() codes
  for entry in "${(@s.:.)LS_COLORS}"; do
    name=${entry%%=*}
    value=${entry#*=}
    # Nur einfache SGR-Farbwerte, keine RGB-/256-Farbparameter oder Escapes.
    if [[ $entry == *=* && $name != *\\* && $value != *[^0-9\;]* &&
          ";$value;" != *(';38;'|';48;'|';58;')* ]]; then
      codes=()
      for code in "${(@s:;:)value}"; do
        [[ $code == 34 ]] && code=36
        codes+=("$code")
      done
      entry="$name=${(j:;:)codes}"
    fi
    entries+=("$entry")
  done
  LS_COLORS=${(j.:.)entries}
}
