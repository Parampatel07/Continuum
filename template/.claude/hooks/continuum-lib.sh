# shellcheck shell=bash
# Continuum shared helpers, sourced by sync-start.sh and sync-end.sh.
# Rules: bash 3.2 compatible, no jq, never lose user work, always exit 0 from hooks.

# ---------- JSON output (no jq) ----------

# Escape a string for use inside a JSON string literal.
continuum_json_escape() {
  local s=$1 bs="\\" dq='"'
  s=${s//"$bs"/"$bs$bs"}
  s=${s//"$dq"/"$bs$dq"}
  s=${s//$'\n'/\\n}
  s=${s//$'\r'/\\r}
  s=${s//$'\t'/\\t}
  # Drop other control characters.
  s=$(printf '%s' "$s" | tr -d '\000-\010\013\014\016-\037')
  printf '%s' "$s"
}

# {"systemMessage": msg}
continuum_emit_message() {
  printf '{"systemMessage": "%s"}\n' "$(continuum_json_escape "$1")"
}

# {"decision": "block", "reason": reason}
continuum_emit_block() {
  printf '{"decision": "block", "reason": "%s"}\n' "$(continuum_json_escape "$1")"
}

# SessionStart output: message for the user, message + context for Claude.
continuum_emit_start() {
  printf '{"systemMessage": "%s", "hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": "%s"}}\n' \
    "$(continuum_json_escape "$1")" "$(continuum_json_escape "$2")"
}

# ---------- Config: .claude/continuum.json (flat JSON, read without jq) ----------

CONTINUUM_CONFIG_TEXT=""

continuum_load_config() {
  local f=".claude/continuum.json"
  CONTINUUM_CONFIG_TEXT=""
  [ -f "$f" ] && CONTINUUM_CONFIG_TEXT=$(tr '\n\r\t' '   ' < "$f")
}

# continuum_cfg_bool key default -> prints true|false
continuum_cfg_bool() {
  local v
  v=$(printf '%s' "$CONTINUUM_CONFIG_TEXT" | sed -nE "s/.*\"$1\"[[:space:]]*:[[:space:]]*(true|false).*/\\1/p")
  printf '%s' "${v:-$2}"
}

# continuum_cfg_str key default
continuum_cfg_str() {
  local v
  v=$(printf '%s' "$CONTINUUM_CONFIG_TEXT" | sed -nE "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"([^\"]*)\".*/\\1/p")
  printf '%s' "${v:-$2}"
}

# continuum_cfg_num key default
continuum_cfg_num() {
  local v
  v=$(printf '%s' "$CONTINUUM_CONFIG_TEXT" | sed -nE "s/.*\"$1\"[[:space:]]*:[[:space:]]*([0-9]+).*/\\1/p")
  printf '%s' "${v:-$2}"
}

# continuum_cfg_array key default... -> one item per line.
# The key missing means the defaults; an empty array [] means no items.
continuum_cfg_array() {
  local key=$1 body
  shift
  if printf '%s' "$CONTINUUM_CONFIG_TEXT" | grep -Eq "\"$key\"[[:space:]]*:[[:space:]]*\\["; then
    body=$(printf '%s' "$CONTINUUM_CONFIG_TEXT" | sed -nE "s/.*\"$key\"[[:space:]]*:[[:space:]]*\\[([^]]*)\\].*/\\1/p")
    printf '%s' "$body" | grep -o '"[^"]*"' | sed 's/^"//; s/"$//'
  else
    local d
    for d in "$@"; do printf '%s\n' "$d"; done
  fi
}

# ---------- git helpers ----------

# Run git without ever prompting for credentials (a prompt would hang the hook).
continuum_git() {
  GIT_TERMINAL_PROMPT=0 GIT_ASKPASS=true git "$@"
}

# Current branch name, empty when HEAD is detached. Works on an unborn branch.
continuum_branch() {
  git symbolic-ref -q --short HEAD 2>/dev/null
}

continuum_has_remote() {
  git remote 2>/dev/null | grep -qx "$1"
}

# Prints the name of an operation in progress (rebase, merge, ...) or nothing.
continuum_operation_in_progress() {
  local p
  for p in rebase-merge rebase-apply; do
    [ -d "$(git rev-parse --git-path "$p")" ] && { printf 'rebase'; return; }
  done
  [ -f "$(git rev-parse --git-path MERGE_HEAD)" ] && { printf 'merge'; return; }
  [ -f "$(git rev-parse --git-path CHERRY_PICK_HEAD)" ] && { printf 'cherry-pick'; return; }
  [ -f "$(git rev-parse --git-path REVERT_HEAD)" ] && { printf 'revert'; return; }
  [ -f "$(git rev-parse --git-path BISECT_LOG)" ] && { printf 'bisect'; return; }
}

# ---------- Secret guard ----------

CONTINUUM_SECRET_PATTERNS=""

continuum_load_secret_patterns() {
  CONTINUUM_SECRET_PATTERNS=$(continuum_cfg_array extraSecretPatterns)
}

# Is this path a likely secret? Matches on the file name only.
continuum_is_secret() {
  local name=${1##*/} p
  case "$name" in
    .env.example|.env.sample|.env.template|.env.dist|*.pub) return 1 ;;
    .env|.env.*|*.pem|*.key|*.p12|*.pfx|*.jks|*.keystore) return 0 ;;
    id_rsa|id_rsa.*|id_dsa|id_dsa.*|id_ecdsa|id_ecdsa.*|id_ed25519|id_ed25519.*) return 0 ;;
    credentials|credentials.*|.netrc|.pgpass) return 0 ;;
  esac
  if [ -n "$CONTINUUM_SECRET_PATTERNS" ]; then
    while IFS= read -r p; do
      [ -n "$p" ] || continue
      # shellcheck disable=SC2254
      case "$name" in $p) return 0 ;; esac
    done <<EOF
$CONTINUUM_SECRET_PATTERNS
EOF
  fi
  return 1
}

# Reads `git status --porcelain -z` and sorts changed paths into two lists
# (newline separated): CONTINUUM_SAFE_PATHS and CONTINUUM_SECRET_PATHS.
# Also sets CONTINUUM_STAGED_SECRETS for secret paths that are already staged.
# Dirty submodule contents are ignored (they can't be committed from here).
continuum_scan_changes() {
  CONTINUUM_SAFE_PATHS=""
  CONTINUUM_SECRET_PATHS=""
  CONTINUUM_STAGED_SECRETS=""
  local entry xy path skip_next=0
  while IFS= read -r -d '' entry; do
    if [ "$skip_next" = 1 ]; then
      # Original path of a rename/copy: stage it too so the old name is removed.
      skip_next=0
      continuum_is_secret "$entry" || CONTINUUM_SAFE_PATHS="$CONTINUUM_SAFE_PATHS$entry
"
      continue
    fi
    xy=${entry:0:2}
    path=${entry:3}
    case "$xy" in R*|C*) skip_next=1 ;; esac
    if continuum_is_secret "$path"; then
      CONTINUUM_SECRET_PATHS="$CONTINUUM_SECRET_PATHS$path
"
      case "$xy" in "?"*|" "*) ;; *) CONTINUUM_STAGED_SECRETS="$CONTINUUM_STAGED_SECRETS$path
" ;; esac
    else
      CONTINUUM_SAFE_PATHS="$CONTINUUM_SAFE_PATHS$path
"
    fi
  done < <(git status --porcelain -z --untracked-files=all --ignore-submodules=dirty 2>/dev/null)
}

# Secret files added or changed in commits that are about to be pushed.
# Args: the rev-list range, e.g. "@{u}..HEAD" or "HEAD --not --remotes=origin".
continuum_outgoing_secrets() {
  local f
  # shellcheck disable=SC2086
  git log --diff-filter=AMCR --name-only --format= $1 2>/dev/null | sort -u | while IFS= read -r f; do
    [ -n "$f" ] && continuum_is_secret "$f" && printf '%s\n' "$f"
  done
}

# Join newline-separated items into "a, b, c".
continuum_join() {
  printf '%s' "$1" | sed '/^$/d' | paste -sd ',' - | sed 's/,/, /g'
}
