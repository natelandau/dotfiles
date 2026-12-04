_neatfileProject_() {
    # File documents into one neatfile project, or show neatfile's help
    local project="$1"
    shift
    if [[ $1 == "--help" || $1 == "-h" ]]; then
        neatfile --help
    else
        neatfile process --project="${project}" --confirm "$@"
    fi
}

wfile() { _neatfileProject_ work "$@"; }     # File work documents using neatfile
pfile() { _neatfileProject_ personal "$@"; } # File personal documents using neatfile
