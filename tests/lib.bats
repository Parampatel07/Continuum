#!/usr/bin/env bats
# Unit tests for continuum-lib.sh: JSON escaping, config parsing, secret matching.

load helpers

setup() {
  [ "$HOOK_IMPL" = bash ] || skip "bash library tests (the PowerShell hooks are covered by the hook tests)"
  # shellcheck source=/dev/null
  . "$HOOKS/continuum-lib.sh"
}

@test "json escape produces valid JSON for quotes, backslashes, newlines and tabs" {
  s=$'say "hi" \\ path\\to\nnew line\tand tab'
  out=$(printf '{"m": "%s"}' "$(continuum_json_escape "$s")")
  [ "$(printf '%s' "$out" | jqr -r .m)" = "$s" ]
}

@test "json escape drops other control characters" {
  out=$(printf '{"m": "%s"}' "$(continuum_json_escape $'a\001b')")
  [ "$(printf '%s' "$out" | jqr -r .m)" = "ab" ]
}

@test "emit_start and emit_block print valid JSON" {
  continuum_emit_start 'a "b"' 'c' | jq -e '.hookSpecificOutput.hookEventName == "SessionStart"'
  continuum_emit_block 'x' | jq -e '.decision == "block"'
  continuum_emit_message 'y' | jq -e '.systemMessage == "y"'
}

@test "config: values are read and missing keys use defaults" {
  CONTINUUM_CONFIG_TEXT='{ "autoPush": false, "remote": "upstream", "progressMaxLines": 25,
    "protectedBranches": ["prod", "release"] }'
  [ "$(continuum_cfg_bool autoPush true)" = false ]
  [ "$(continuum_cfg_bool autoCommit true)" = true ]
  [ "$(continuum_cfg_str remote origin)" = upstream ]
  [ "$(continuum_cfg_str docsDir docs)" = docs ]
  [ "$(continuum_cfg_num progressMaxLines 40)" = 25 ]
  [ "$(continuum_cfg_array protectedBranches main master | paste -sd, -)" = "prod,release" ]
}

@test "config: missing array uses defaults, empty array means none" {
  CONTINUUM_CONFIG_TEXT='{}'
  [ "$(continuum_cfg_array protectedBranches main master | paste -sd, -)" = "main,master" ]
  CONTINUUM_CONFIG_TEXT='{"protectedBranches": []}'
  [ -z "$(continuum_cfg_array protectedBranches main master)" ]
}

@test "secret matcher: catches common secret files" {
  for f in .env .env.local config/.env.production key.pem server.key cert.p12 id_rsa id_ed25519 \
           .ssh/id_ecdsa credentials aws/credentials.json .netrc app.keystore; do
    continuum_is_secret "$f" || { echo "missed: $f"; return 1; }
  done
}

@test "secret matcher: leaves normal files alone" {
  for f in .env.example .env.sample .env.template id_rsa.pub README.md src/key.ts environment.md docs/keys.md; do
    if continuum_is_secret "$f"; then echo "false positive: $f"; return 1; fi
  done
}

@test "secret matcher: extraSecretPatterns from config" {
  CONTINUUM_CONFIG_TEXT='{"extraSecretPatterns": ["*.secret", "token.txt"]}'
  continuum_load_secret_patterns
  continuum_is_secret "a/b/x.secret"
  continuum_is_secret "token.txt"
  if continuum_is_secret "notes.txt"; then false; fi
}
