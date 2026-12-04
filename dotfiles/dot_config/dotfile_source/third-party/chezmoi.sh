alias chez='chezmoi'

if command -v code >/dev/null; then
    alias cdot='code "${XDG_DATA_HOME}/chezmoi/."'
else
    alias cdot='cd "${XDG_DATA_HOME}/chezmoi"'
fi
