#!/bin/bash
# Foodly REVIEW gate — PreToolUse hook for the Bash tool.
#
# Denies `git push` until the `review` skill checklist
# (.claude/skills/review/SKILL.md) has run and the user has signed off.
#
# Bypass token: prefix the push command with FOODLY_REVIEW_OK=1. The review
# skill does this only after explicit user approval, e.g.
#   FOODLY_REVIEW_OK=1 git push origin main
set -euo pipefail

payload="$(cat)"
command_line="$(printf '%s' "$payload" | jq -r '.tool_input.command // empty' 2>/dev/null || true)"

# Not a git push -> silent pass-through.
if ! printf '%s' "$command_line" | grep -Eq '(^|[;&|[:space:]])git([[:space:]]+[^|;&[:space:]]+)*[[:space:]]+push([[:space:]]|[;&|]|$)'; then
  exit 0
fi

# Review already signed off for this push -> allow.
if printf '%s' "$command_line" | grep -q 'FOODLY_REVIEW_OK=1'; then
  exit 0
fi

jq -n '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: "Foodly REVIEW gate: pre-push review required. Invoke the review skill (.claude/skills/review/SKILL.md) and complete its checklist (Figma + CLAUDE.md rules), then use AskUserQuestion so the user can bypass individual checks. Only after the user approves, re-run the exact same push with the bypass token: FOODLY_REVIEW_OK=1 <original git push command>. If the user declines, do not push and say why."
  }
}'
