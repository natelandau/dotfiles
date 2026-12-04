# shellcheck disable=SC2034,SC2154

_promptGit_() {
    # Print " on <branch> [flags]" for the prompt from one `git status` call, since
    # this runs before every prompt. Flags: + staged, ! unstaged, ? untracked, $ stashed
    local status_output line head='' oid='' staged='' unstaged='' untracked='' stashed='' flags

    # --no-optional-locks keeps the prompt from taking index.lock, which would make
    # a git command running at the same moment in another process fail
    status_output="$(git --no-optional-locks status --porcelain=v2 --branch --show-stash --ignore-submodules 2>/dev/null)" || return 0

    while IFS= read -r line; do
        case ${line} in
            '# branch.head '*) head="${line#'# branch.head '}" ;;
            '# branch.oid '*) oid="${line#'# branch.oid '}" ;;
            '# stash '*) stashed='$' ;;
            '1 '* | '2 '*)
                [[ ${line:2:1} != . ]] && staged='+'
                [[ ${line:3:1} != . ]] && unstaged='!'
                ;;
            'u '*)
                staged='+'
                unstaged='!'
                ;;
            '? '*) untracked='?' ;;
        esac
    done <<<"${status_output}"

    [[ ${head} == '(detached)' ]] && head="${oid:0:7}"
    flags="${staged}${unstaged}${untracked}${stashed}"
    [[ -n ${flags} ]] && flags=" [${flags}]"

    # \001 and \002 mark the color codes as zero-width, like \[ \] in PS1
    printf '\001%s\002 on \001%s\002%s' "${white}" "${purple}" "${head}${flags}"
}

export PS1="\[$white\]________________________________________________________________________________\n| \
\[${bold}${purple}\]\u \[$white\]at \[$yellow\]\h \
\[$white\]in \[$green\]\w\$(_promptGit_)\[$white\]\[$reset\] \
\n\[$white\]| =>\[$reset\] "
export PS2="\[$white\]→ \[$reset\]"
