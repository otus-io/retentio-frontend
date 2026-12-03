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
# `git push` at the start of a command segment (string start, newline, ; & | a subshell, or after do/then/else),
# optionally after VAR=value prefixes and git global options such as -C <dir>.
SEP=$'(^|[;&|(\n]|[[:space:]](do|then|else))[[:space:]]*'
ENV_VARS='([A-Za-z_][A-Za-z0-9_]*=[^[:space:]]*[[:space:]]+)*'
GIT_OPTS='(-[Cc][[:space:]]+[^[:space:]]+[[:space:]]+)*'
PUSH_RE="${SEP}${ENV_VARS}git[[:space:]]+${GIT_OPTS}push([[:space:];&|)]|$)"
[[ "$COMMAND" =~ $PUSH_RE ]] || exit 0
[[ "${BASH_REMATCH[0]}" =~ CLAUDE_SKIP_PR_REVIEWS=1[[:space:]] ]] && exit 0
# The push's own arguments, up to the next ; & or |. None when the match already ended at a separator.
PUSH_ARGS=""
if [[ "${BASH_REMATCH[0]: -1}" =~ [[:space:]] ]]; then
    PUSH_ARGS=" ${COMMAND#*"${BASH_REMATCH[0]}"}"
    PUSH_ARGS="${PUSH_ARGS%%[;&|]*}"
fi
# Pushes that publish no reviewable commits.
[[ "$PUSH_ARGS " =~ [[:space:]](--dry-run|--delete|-n|-d)[[:space:]] ]] && exit 0

# The command is left out on purpose: the agent knows what it ran, and echoing it back would replay any text in it.
CONTEXT="A git push just ran. If it pushed commits to a branch with an open pull request, run the \
address-pr-reviews skill for each repo it pushed (read .claude/skills/address-pr-reviews/SKILL.md): wait for CI \
and the review bots in the background, verify every review comment against the code, fix the valid ones, and reply \
to each comment with the fix commit link or the reason it was not changed. If the push failed or went to main, do \
nothing."
jq -n --arg ctx "$CONTEXT" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $ctx}}'
