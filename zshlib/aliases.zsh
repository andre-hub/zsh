# These shortcuts do not depend on a personal gitconfig.
alias g='git'
alias gco='git commit'
alias gfe='git fetch --all --tags --prune'
alias gps='git push'
alias gpl='git pull --ff-only'
alias gst='git status -sb'
alias gss='git status -s'
alias gaa='git add .'
alias gbr='git branch'
alias gif='git diff'
alias gcl='git clone'
alias gcp='git cherry-pick'
alias glg='git log --graph --oneline --decorate'
alias grb='git rebase'
alias grh='git reset HEAD'
alias ggpull='git pull origin $(git_current_branch)'
alias ggpush='git push origin $(git_current_branch)'

# Portable general-purpose aliases.
alias history='fc -l 1'
if (( $+commands[htop] )); then
  alias ht='htop'
  alias top='htop'
fi
alias Y='date +%Y-%m-%d'
alias rsync='rsync --human-readable --progress --recursive -t'
if [[ $OSTYPE == linux* ]] && (( $+commands[ip] )); then
  alias ip='ip --color'
  alias ipb='ip --color --brief'
fi
if ! (( $+commands[tree] )); then
  alias tree="find . -print | sed -e 's;[^/]*/;|____;g;s;____|; |;g'"
fi
