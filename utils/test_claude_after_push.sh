#!/bin/bash

# Tests for utils/claude-after-push.sh. Run: utils/test_claude_after_push.sh (needs jq). Exits non-zero on failure.

HOOK="$(cd "$(dirname "$0")" && pwd)/claude-after-push.sh"
FAILED=0

# expect <fire|skip> <command> [env assignment]: feeds the hook a PostToolUse payload and checks its output.
# The session's own CLAUDE_SKIP_PR_REVIEWS is reset first, so only the optional assignment can opt out.
expect() {
    local want="$1" cmd="$2" out got
    out="$(jq -n --arg c "$cmd" '{tool_input:{command:$c}}' |
        env CLAUDE_SKIP_PR_REVIEWS=0 ${3:+"$3"} /bin/bash "$HOOK")"
    got=skip
    if [ -n "$out" ]; then
        got=fire
        if ! jq -e '.hookSpecificOutput.hookEventName == "PostToolUse"
            and (.hookSpecificOutput.additionalContext | contains("address-pr-reviews"))' <<<"$out" >/dev/null; then
            got="bad output"
        fi
    fi
    if [ "$got" != "$want" ]; then
        echo "FAIL: want $want, got $got: $cmd ${3:-}"
        FAILED=1
    fi
}

# Plain pushes and command boundaries.
expect fire 'git push'
expect fire 'git push -u origin feat-x'
expect fire 'cd a && git push'
expect fire 'make || git push'
expect fire $'echo hi\ngit push'
expect fire '(git push)'
expect fire 'for r in a b; do git -C $r push; done'
expect fire 'if true; then git push; fi'
expect fire 'FOO=1 git push'
expect fire $'echo a\\\n; git push'
expect fire $'git -C dir \\\n  push origin x'
expect fire $'git push \\\n  --force-with-lease'
expect skip $'git push \\\n  --dry-run'
expect fire $'# note \\\ngit push origin x'
expect fire $'echo hi # a; b \\\ngit push'
expect skip 'echo a#b; echo "#"; git status'
expect skip '# git push'
expect fire 'echo ""#x; git push'
expect fire "echo ''#; git push"
expect fire $'echo a\\\n#b; git push'
expect skip $'echo a \\\n#b; git push'
expect fire $'echo "a\n#b"; git push'

# Global options, quoted or not.
expect fire 'git -C dir push'
expect fire 'git -C "my dir" push'
expect fire "git -C 'my dir' push origin x"
expect fire 'git -C my\ dir push'
expect fire 'git -c "core.x=a b" -C d push'
expect fire 'git --no-pager push'
expect fire 'git -P -C d push'
expect fire 'git -p push'
expect fire 'git --paginate push'
expect fire 'git --git-dir=.git --work-tree=. push'

# Not a push.
expect skip ''
expect skip 'git status'
expect skip 'git pushx'
expect skip 'echo git push'

# Separators inside quotes or escaped are not command boundaries.
expect skip 'echo "; git push"'
expect skip "echo 'a | git push'"
expect skip 'echo "x \" ; git push"'
expect skip 'echo x\;git push'
expect skip $'echo "a\n; git push"'

# Pushes that publish no reviewable commits.
expect skip 'git push --dry-run'
expect skip 'git push -n origin x'
expect skip 'git push origin --delete x'
expect skip 'git push -d origin x'
expect skip 'git push -fn origin x'
expect skip 'git push -fd origin x'
expect fire 'git push -fu origin x'
expect fire 'git push -odraft origin x'
expect skip 'git push -no draft origin x'
expect fire 'git push -o -n origin x'
expect fire 'git push --push-option -d origin x'
expect skip 'git push -o ci.skip -n origin x'
expect skip 'git -C "my dir" push "--dry-run"'
expect skip 'git push --dry-run; echo done'

# Opt-outs: per push, and for the whole session.
expect skip 'CLAUDE_SKIP_PR_REVIEWS=1 git push'
expect skip 'CLAUDE_SKIP_PR_REVIEWS="1" git push'
expect fire 'CLAUDE_SKIP_PR_REVIEWS=0 git push'
expect skip 'git push' CLAUDE_SKIP_PR_REVIEWS=1

# Each push segment is judged on its own.
expect fire 'CLAUDE_SKIP_PR_REVIEWS=1 git push; git -C other push'
expect fire 'git push --dry-run && git push'
expect fire 'git push;git push --dry-run'
expect fire $'git push -n\ngit push'
expect fire $'git push\ngit push -n'
expect fire $'git push\necho -n hi'
expect fire 'X=CLAUDE_SKIP_PR_REVIEWS=1 git push'
expect skip 'CLAUDE_SKIP_PR_REVIEWS=1 git push && git push --delete origin x'

# Input that is not JSON leaves the hook silent and successful, even when it mentions a push.
if ! out="$(echo 'not json git push' | env CLAUDE_SKIP_PR_REVIEWS=0 /bin/bash "$HOOK" 2>/dev/null)" ||
    [ -n "$out" ]; then
    echo "FAIL: invalid JSON input did not exit 0 silently"
    FAILED=1
fi

# Without jq the hook stays silent.
NO_JQ="$(mktemp -d)"
out="$(echo '{"tool_input":{"command":"git push"}}' | env CLAUDE_SKIP_PR_REVIEWS=0 PATH="$NO_JQ" /bin/bash "$HOOK")"
rm -rf "$NO_JQ"
if [ -n "$out" ]; then
    echo "FAIL: emitted context without jq"
    FAILED=1
fi

[ "$FAILED" = 0 ] && echo "claude-after-push: all tests passed"
exit "$FAILED"
