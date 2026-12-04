# Run startup scripts

# The exported flag shows the banner once per login, even when a bash login shell hands off to zsh
if [[ -f "${HOME}/bin/linux-startup.sh" && -z ${LINUX_STARTUP_SHOWN:-} ]]; then
    export LINUX_STARTUP_SHOWN=1
    "${HOME}/bin/linux-startup.sh"
fi

# Aliases and Functions

alias sag='sudo apt-get'

aup() {
    # List available updated from apt-get

    sudo apt update
    apt list --upgradable
}

# Systemctl aliases

alias reboot="sudo systemctl reboot"
alias sstop="sudo systemctl stop"
alias sstatus="sudo systemctl status"

# Start and then view status of service
sstart() {
    sudo systemctl start "$1"
    sudo systemctl status "$1"
}

# Restart and then view status of service
srestart() {
    sudo systemctl restart "$1"
    sudo systemctl status "$1"
}

# Journalctl aliases
alias logs='sudo journalctl -fu'
alias logs-all='sudo journalctl -u'

# Shells started outside a logind session (su, some ssh and tmux paths) lack these,
# which breaks systemctl --user and tools that keep sockets in the runtime dir.
_runtime_dir="/run/user/${UID}"
if [[ -z ${XDG_RUNTIME_DIR:-} && -d ${_runtime_dir} && -O ${_runtime_dir} ]]; then
    export XDG_RUNTIME_DIR="${_runtime_dir}"
    if [[ -z ${DBUS_SESSION_BUS_ADDRESS:-} && -S ${XDG_RUNTIME_DIR}/bus ]]; then
        export DBUS_SESSION_BUS_ADDRESS="unix:path=${XDG_RUNTIME_DIR}/bus"
    fi
fi
unset _runtime_dir
