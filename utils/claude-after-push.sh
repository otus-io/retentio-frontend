#!/bin/bash

# =============================================================================
# Claude Code PostToolUse hook: after a `git push`, asks the agent to run the
# address-pr-reviews skill (wait for CI and review bots, verify each comment,
# fix the valid ones, reply on the PR). Git itself has no post-push hook.
# Set CLAUDE_SKIP_PR_REVIEWS=1 to turn it off for a session, or prefix one push with it
# (`CLAUDE_SKIP_PR_REVIEWS=1 git push`): the skill does that for its own pushes, so they don't start a second loop.
# =============================================================================

[ "$CLAUDE_SKIP_PR_REVIEWS" = "1" ] && exit 0
command -v jq &> /dev/null || exit 0

COMMAND="$(jq -r '.tool_input.command // empty')"
# Most Bash calls are not pushes: leave before the parsing below.
[[ "$COMMAND" == *push* ]] || exit 0

# Rewrites the command so the regexes below see shell words, without evaluating anything: quote characters are
# dropped, and whitespace or separators inside quotes (or after a backslash) become `_`. A quoted `-C "my dir"`
# then reads as one word, and `echo "; git push"` holds no command boundary.
shell_words() {
    # awk walks the text once; bash's ${var:i:1} rescans from the start on every read, which stalls on long commands.
    printf '%s' "$1" | awk '
        # atword: the next raw character starts a word, so an unquoted # there begins a comment.
        BEGIN { atword = 1 }
        {
            line = $0; n = length(line); out = ""
            if (!joined && quote == "") atword = 1
            joined = 0
            for (i = 1; i <= n; i++) {
                c = substr(line, i, 1)
                if (c == "\\" && quote != "\047") {
                    if (++i > n) { joined = 1; break }
                    c = substr(line, i, 1)
                    out = out (c ~ /[[:space:];&|()]/ ? "_" : c)
                    atword = 0
                } else if (quote == "" && c == "#" && atword) {
                    # A comment runs to the end of the line, and a backslash inside it does not continue the line.
                    break
                } else if (quote == "" && (c == "\047" || c == "\"")) {
                    quote = c; atword = 0
                } else if (quote != "" && c == quote) {
                    quote = ""
                } else if (quote != "" && c ~ /[[:space:];&|()]/) {
                    out = out "_"
                } else {
                    out = out c
                    atword = (quote == "" && c ~ /[[:space:];&|()]/)
                }
            }
            # A backslash-newline is removed, joining the lines; a newline inside quotes is part of a word.
            printf "%s%s", out, (joined ? "" : (quote != "" ? "_" : "\n"))
        }'
}
COMMAND="$(shell_words "$COMMAND")"

# `git push` at the start of a command segment (string start, newline, ; & | a subshell, or after do/then/else),
# optionally after VAR=value prefixes and git global options: -C <dir>, -c <name=value>, -p, -P and --long[=value].
SEP=$'(^|[;&|(\n]|[[:space:]](do|then|else))[[:space:]]*'
ENV_VARS='([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*'
GIT_OPTS='((-[Cc][[:space:]]+[^[:space:]]+|-[pP]|--[a-z][a-z-]*(=[^[:space:]]*)?)[[:space:]]+)*'
PUSH_RE="${SEP}${ENV_VARS}git[[:space:]]+${GIT_OPTS}push([[:space:];&|)]|$)"
# Each push segment is judged on its own; one eligible push is enough.
ELIGIBLE=""
REST="$COMMAND"
while [ -z "$ELIGIBLE" ] && [[ "$REST" =~ $PUSH_RE ]]; do
    # Saved now: every later =~ overwrites BASH_REMATCH.
    PUSH_MATCH="${BASH_REMATCH[0]}"
    AFTER="${REST#*"$PUSH_MATCH"}"
    # The push's own arguments, up to the next separator. None when the match already ended at one.
    PUSH_ARGS=""
    # A match that ended at a newline also ended its command: the next line is not its arguments.
    if [[ "${PUSH_MATCH: -1}" == [[:blank:]] ]]; then
        PUSH_ARGS=" ${AFTER%%[;&|$'\n']*}"
        REST="${AFTER#"${PUSH_ARGS# }"}"
    else
        REST=";$AFTER"
    fi
    # Skipped: pushes the caller opted out of, and pushes that publish no reviewable commits.
    [[ "$PUSH_MATCH" =~ (^|[[:space:]\;\&\|\(])CLAUDE_SKIP_PR_REVIEWS=1[[:space:]] ]] && continue
    # Values of options that take one, such as `-o -n`, are not flags.
    FLAGS="$(sed -E 's/[[:space:]](-o|--push-option|--repo|--receive-pack|--exec)[[:space:]]+[^[:space:]]+/ /g' \
        <<<"$PUSH_ARGS ")"
    # -n and -d also count inside a group of short flags, such as -fn, but not after -o, whose value follows it.
    [[ "$FLAGS " =~ [[:space:]](--dry-run|--delete|-[A-Za-np-z]*[nd][A-Za-z]*)[[:space:]] ]] && continue
    ELIGIBLE=1
done
[ -n "$ELIGIBLE" ] || exit 0

# The command is left out on purpose: the agent knows what it ran, and echoing it back would replay any text in it.
CONTEXT="A git push just ran. If it pushed commits to a branch with an open pull request, run the \
address-pr-reviews skill for each repo it pushed (read .claude/skills/address-pr-reviews/SKILL.md): wait for CI \
and the review bots in the background, verify every review comment against the code, fix the valid ones, and reply \
to each comment with the fix commit link or the reason it was not changed. If the push failed or went to main, do \
nothing."
jq -n --arg ctx "$CONTEXT" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $ctx}}'
