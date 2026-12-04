# shellcheck disable=SC2034
# (Color variables are assigned here but consumed by the files that include this template.)

_setColors_() {
    # DESC:
    #         Set the bold/underline/reverse/reset attributes and the named color
    #         variables used by alerts and the shell prompt.
    # ARGS:
    #         None
    # OUTS:
    #         Sets shell variables in the calling scope
    # USAGE:
    #         _setColors_; printf "%s\n" "${blue}Some text${reset}"

    # Literal escape codes rather than tput: each tput call forks, and shells run
    # this at every start
    if [[ "${TERM:-dumb}" != dumb ]]; then
        bold=$'\e[1m'
        underline=$'\e[4m'
        reverse=$'\e[7m'
        reset=$'\e[0m'

        if [[ "${TERM}" == *256color* || "${COLORTERM:-}" == truecolor || "${COLORTERM:-}" == 24bit ]]; then
            white=$'\e[38;5;231m'
            blue=$'\e[38;5;38m'
            yellow=$'\e[93m'
            green=$'\e[38;5;82m'
            red=$'\e[91m'
            purple=$'\e[38;5;171m'
            gray=$'\e[38;5;250m'
        else
            white=$'\e[37m'
            blue=$'\e[34m'
            yellow=$'\e[33m'
            green=$'\e[32m'
            red=$'\e[91m'
            purple=$'\e[95m'
            gray=$'\e[37m'
        fi
    else
        bold="\033[4;37m"
        reset="\033[0m"
        underline="\033[4;37m"
        reverse=""
        white="\033[0;37m"
        blue="\033[0;34m"
        yellow="\033[0;33m"
        green="\033[1;32m"
        red="\033[0;31m"
        purple="\033[0;35m"
        gray="\033[0;37m"
    fi
}
