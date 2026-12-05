#!/usr/bin/env bash
# Continuum installer: adds cross-device sync for Claude Code to the git repo you run it in.
#
#   curl -fsSL https://raw.githubusercontent.com/parampatel07/continuum/main/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- --dry-run      # pass flags like this
#
# It never commits, never pushes, never needs sudo, and never overwrites your own files
# (PROGRESS.md, docs/, your CLAUDE.md text, your other settings). Run with --help for flags.
set -u

REPO="${CONTINUUM_REPO:-parampatel07/continuum}"

usage() {
  cat <<'EOF'
Continuum installer

Usage: install.sh [options]

  --dry-run          Show what would change, change nothing
  --update           Replace Continuum's own files with the new version (keeps your settings and docs)
  --force            Overwrite Continuum's own files even if you edited them
  --uninstall        Remove Continuum (keeps PROGRESS.md and docs/, which are your content)
  --no-docs          Don't create PROGRESS.md and the docs/ files (engine only)
  --docs-dir <dir>   Folder for logs and decisions (default: docs)
  --shell <name>     Hook runner: bash (default, works everywhere incl. cloud) or powershell
  --version <ref>    Install a tag, branch or commit (default: main, or $CONTINUUM_VERSION)
  --source <dir>     Install from a local copy of the Continuum repo (for development)
  -h, --help         Show this help
EOF
}

# ---------- arguments ----------
DRY=false UPDATE=false FORCE=false UNINSTALL=false NO_DOCS=false
DOCS_DIR="" SHELL_KIND="" REF="${CONTINUUM_VERSION:-main}" SOURCE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --dry-run) DRY=true ;;
    --update) UPDATE=true ;;
    --force) FORCE=true ;;
    --uninstall) UNINSTALL=true ;;
    --no-docs) NO_DOCS=true ;;
    --yes|-y) ;;  # accepted for compatibility; the installer never prompts
    --docs-dir) DOCS_DIR="${2:-}"; shift ;;
    --docs-dir=*) DOCS_DIR="${1#*=}" ;;
    --shell) SHELL_KIND="${2:-}"; shift ;;
    --shell=*) SHELL_KIND="${1#*=}" ;;
    --version) REF="${2:-}"; shift ;;
    --version=*) REF="${1#*=}" ;;
    --source) SOURCE="${2:-}"; shift ;;
    --source=*) SOURCE="${1#*=}" ;;
    -h|--help) usage; exit 0 ;;
    *) echo "continuum: unknown option: $1 (see --help)" >&2; exit 2 ;;
  esac
  shift
done

die() { echo "continuum: $*" >&2; exit 1; }

case "$SHELL_KIND" in ""|bash|powershell) ;; *) die "--shell must be bash or powershell" ;; esac
if [ -n "$DOCS_DIR" ]; then
  case "$DOCS_DIR" in
    /*|*..*|*[!A-Za-z0-9._/-]*) die "--docs-dir must be a relative path of letters, digits, . _ - /" ;;
  esac
  DOCS_DIR=${DOCS_DIR%/}
fi

# ---------- target repo ----------
TARGET=$(git rev-parse --show-toplevel 2>/dev/null) || die "run this inside a git repository (git init first)."
cd "$TARGET" || die "cannot enter $TARGET"

# ---------- JSON tool for settings.json (python3, else perl) ----------
JSON_TOOL="${CONTINUUM_JSON_TOOL:-}"
if [ -z "$JSON_TOOL" ]; then
  if command -v python3 >/dev/null 2>&1 && python3 -c 'import json' >/dev/null 2>&1; then JSON_TOOL=python3
  elif command -v perl >/dev/null 2>&1 && perl -MJSON::PP -e1 >/dev/null 2>&1; then JSON_TOOL=perl
  else JSON_TOOL=none
  fi
fi

# ---------- source files ----------
TMP=""
# shellcheck disable=SC2329  # called by the EXIT trap
cleanup() { [ -n "$TMP" ] && rm -rf "$TMP"; }
trap cleanup EXIT

if [ -z "$SOURCE" ] && [ "$UNINSTALL" = false ]; then
  here=$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd)
  if [ -n "$here" ] && [ -f "$here/template/.claude/continuum.json" ] && [ -f "$here/install.sh" ]; then
    SOURCE=$here
  else
    TMP=$(mktemp -d 2>/dev/null || mktemp -d -t continuum) || die "cannot create a temp folder"
    url="https://codeload.github.com/$REPO/tar.gz/$REF"
    if command -v curl >/dev/null 2>&1; then
      curl -fsSL "$url" -o "$TMP/src.tgz" || die "could not download $url"
    elif command -v wget >/dev/null 2>&1; then
      wget -qO "$TMP/src.tgz" "$url" || die "could not download $url"
    else
      die "need curl or wget to download Continuum"
    fi
    tar -xzf "$TMP/src.tgz" -C "$TMP" || die "could not unpack the download"
    for d in "$TMP"/*/; do [ -d "$d/template" ] && SOURCE=${d%/}; done
    [ -n "$SOURCE" ] || die "the download does not contain template/"
  fi
fi
T="$SOURCE/template"
[ "$UNINSTALL" = true ] || [ -f "$T/.claude/continuum.json" ] || die "no template found in $SOURCE"

# ---------- existing config ----------
CONFIG=".claude/continuum.json"
cfg_get() { # key from the existing config (flat JSON)
  [ -f "$CONFIG" ] || return 0
  tr '\n\r\t' '   ' < "$CONFIG" | sed -nE "s/.*\"$1\"[[:space:]]*:[[:space:]]*\"([^\"]*)\".*/\\1/p"
}
DOCS_EXPLICIT=$DOCS_DIR SHELL_EXPLICIT=$SHELL_KIND
[ -n "$DOCS_DIR" ] || DOCS_DIR=$(cfg_get docsDir)
[ -n "$DOCS_DIR" ] || DOCS_DIR=docs
[ -n "$SHELL_KIND" ] || SHELL_KIND=$(cfg_get shell)
[ -n "$SHELL_KIND" ] || SHELL_KIND=bash
VERSION=""
[ "$UNINSTALL" = true ] || VERSION=$(tr '\n' ' ' < "$T/.claude/continuum.json" | sed -nE 's/.*"version"[[:space:]]*:[[:space:]]*"([^"]*)".*/\1/p')

# ---------- reporting ----------
CHANGES=0
report() { # action path [note]
  printf '  %-10s %s%s\n' "$1" "$2" "${3:+  ($3)}"
  case "$1" in created|updated|removed|added) CHANGES=$((CHANGES + 1)) ;; esac
}
if [ "$DRY" = true ]; then
  write_file() { :; }
  echo "Continuum: dry run in $TARGET (nothing will be changed)"
else
  # write_file dest < content
  write_file() { mkdir -p "$(dirname "$1")" && cat > "$1"; }
  echo "Continuum: working in $TARGET"
fi

# Template text with the docs folder applied, always with LF line endings
# (git on Windows may check the template out with CRLF).
render() {
  if [ "$DOCS_DIR" = docs ]; then tr -d '\r' < "$1"; else tr -d '\r' < "$1" | sed "s#docs/#$DOCS_DIR/#g"; fi
}

# ---------- hooks in settings.json ----------
# bash (default): shell form, runs in sh on macOS/Linux/cloud and in Git Bash on Windows.
# powershell: exec form, as the Claude Code docs recommend for PowerShell hooks; needs powershell.exe,
# so only for setups where every device is Windows (decision 0004).
# settings.json merge/unmerge. mode: install|uninstall. Prints the new JSON, or nothing if unchanged.
settings_edit() {
  local mode=$1 file=.claude/settings.json
  case "$JSON_TOOL" in
    python3)
      MODE=$mode SHELL_KIND=$SHELL_KIND python3 - "$file" <<'PY'
import json, os, sys
path = sys.argv[1]
mode, shell = os.environ["MODE"], os.environ["SHELL_KIND"]

def hook(name, timeout, status):
    if shell == "powershell":
        h = {"type": "command", "command": "powershell.exe",
             "args": ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
                      "${CLAUDE_PROJECT_DIR}/.claude/hooks/sync-%s.ps1" % name]}
    else:
        h = {"type": "command", "command": 'bash "$CLAUDE_PROJECT_DIR/.claude/hooks/sync-%s.sh"' % name}
    h["timeout"] = timeout
    h["statusMessage"] = status
    return h

def is_ours(h, marker):
    parts = [str(h.get("command", ""))] + [str(x) for x in h.get("args", []) or []]
    return any(marker in p for p in parts)
text = open(path, encoding="utf-8").read() if os.path.exists(path) else ""
data = json.loads(text) if text.strip() else {}
if not isinstance(data, dict):
    sys.exit("settings.json is not a JSON object")
ours = {
    "SessionStart": ("/.claude/hooks/sync-start.", hook("start", 30, "Continuum: pulling latest from GitHub...")),
    "Stop": ("/.claude/hooks/sync-end.", hook("end", 60, "Continuum: checking GitHub sync...")),
}
hooks = data.get("hooks", {})
for event, (marker, hook) in ours.items():
    groups = hooks.get(event, [])
    placed = False
    new_groups = []
    for g in groups:
        hl = []
        for h in g.get("hooks", []):
            if is_ours(h, marker):
                if mode == "install" and not placed:
                    hl.append(hook)
                    placed = True
                continue
            hl.append(h)
        if hl:
            g = dict(g); g["hooks"] = hl
            new_groups.append(g)
    if mode == "install" and not placed:
        new_groups.append({"hooks": [hook]})
    if new_groups:
        hooks[event] = new_groups
    elif event in hooks:
        del hooks[event]
if hooks:
    data["hooks"] = hooks
elif "hooks" in data:
    del data["hooks"]
out = json.dumps(data, indent=2, ensure_ascii=False) + "\n" if data else ""
if out != text:
    sys.stdout.write(out if out else "{}\n" if mode == "install" else "<EMPTY>")
PY
      ;;
    perl)
      MODE=$mode SHELL_KIND=$SHELL_KIND perl -MJSON::PP -e '
use strict; use warnings;
my $path = $ARGV[0];
my ($mode, $shell) = @ENV{qw(MODE SHELL_KIND)};
sub hook {
  my ($name, $timeout, $status) = @_;
  my $h = $shell eq "powershell"
    ? {type => "command", command => "powershell.exe",
       args => ["-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "\${CLAUDE_PROJECT_DIR}/.claude/hooks/sync-$name.ps1"]}
    : {type => "command", command => "bash \"\$CLAUDE_PROJECT_DIR/.claude/hooks/sync-$name.sh\""};
  $h->{timeout} = $timeout; $h->{statusMessage} = $status;
  return $h;
}
sub is_ours {
  my ($h, $marker) = @_;
  for my $p ($h->{command} // "", @{$h->{args} || []}) { return 1 if index($p, $marker) >= 0 }
  return 0;
}
my $text = "";
if (-e $path) { local $/; open my $fh, "<:encoding(UTF-8)", $path or die; $text = <$fh>; }
my $json = JSON::PP->new->utf8(0)->pretty->canonical->indent_length(2);
my $data = $text =~ /\S/ ? $json->decode($text) : {};
die "settings.json is not a JSON object\n" unless ref $data eq "HASH";
my %ours = (
  SessionStart => ["/.claude/hooks/sync-start.", hook("start", 30, "Continuum: pulling latest from GitHub...")],
  Stop => ["/.claude/hooks/sync-end.", hook("end", 60, "Continuum: checking GitHub sync...")],
);
my $hooks = $data->{hooks} || {};
for my $event (sort keys %ours) {
  my ($marker, $hook) = @{$ours{$event}};
  my ($placed, @new) = (0);
  for my $g (@{$hooks->{$event} || []}) {
    my @hl;
    for my $h (@{$g->{hooks} || []}) {
      if (is_ours($h, $marker)) {
        if ($mode eq "install" && !$placed) { push @hl, $hook; $placed = 1 }
        next;
      }
      push @hl, $h;
    }
    push @new, {%$g, hooks => \@hl} if @hl;
  }
  push @new, {hooks => [$hook]} if $mode eq "install" && !$placed;
  if (@new) { $hooks->{$event} = \@new } else { delete $hooks->{$event} }
}
if (%$hooks) { $data->{hooks} = $hooks } else { delete $data->{hooks} }
my $out = %$data ? $json->encode($data) : "";
$out =~ s/^((?:   )+)/" " x (length($1) * 2 \/ 3)/gme;
$out .= "\n" if $out ne "" && $out !~ /\n\z/;
if ($out ne $text) { binmode STDOUT, ":encoding(UTF-8)"; print($out ne "" ? $out : ($mode eq "install" ? "{}\n" : "<EMPTY>")); }
' "$file"
      ;;
    *) return 3 ;;
  esac
}

apply_settings() { # install|uninstall
  local out rc
  out=$(settings_edit "$1"); rc=$?
  if [ $rc -eq 3 ]; then
    report skipped .claude/settings.json "no python3 or perl found: add the hooks by hand, see $SOURCE/template/.claude/settings.json"
    return
  fi
  [ $rc -eq 0 ] || { report error .claude/settings.json "could not read it as JSON; fix it and run again"; return; }
  if [ -z "$out" ]; then
    report unchanged .claude/settings.json
  elif [ "$out" = "<EMPTY>" ]; then
    [ "$DRY" = true ] || rm -f .claude/settings.json
    report removed .claude/settings.json "it held only Continuum's hooks"
  else
    local action=updated
    [ -f .claude/settings.json ] || action=created
    printf '%s\n' "$out" | write_file .claude/settings.json
    report "$action" .claude/settings.json "hooks"
  fi
}

# ---------- file helpers ----------
# Engine file: Continuum owns it. Install: create, or skip if the user changed it (unless --force/--update).
install_engine_file() { # rel-path [mode]
  local rel=$1 src="$T/$1" new
  new=$(render "$src"; printf x); new=${new%x}
  if [ -f "$rel" ]; then
    local old
    old=$(cat "$rel"; printf x); old=${old%x}
    if [ "$old" = "$new" ]; then
      report unchanged "$rel"
    elif [ "$UPDATE" = true ] || [ "$FORCE" = true ]; then
      printf '%s' "$new" | write_file "$rel"
      report updated "$rel"
    else
      report skipped "$rel" "exists and differs; use --update to replace it"
    fi
  else
    printf '%s' "$new" | write_file "$rel"
    report created "$rel"
  fi
  if [ "${2:-}" = exec ] && [ "$DRY" = false ] && [ -f "$rel" ]; then chmod +x "$rel"; fi
}

# User file: create only if missing, never touch otherwise.
install_user_file() { # template-rel dest-rel
  if [ -e "$2" ]; then
    report unchanged "$2" "yours, left as is"
  else
    render "$T/$1" | write_file "$2"
    report created "$2"
  fi
}

ENGINE_FILES=".claude/hooks/continuum-lib.sh .claude/hooks/sync-start.sh .claude/hooks/sync-end.sh
.claude/hooks/continuum-lib.ps1 .claude/hooks/sync-start.ps1 .claude/hooks/sync-end.ps1
.claude/commands/handoff.md .claude/commands/decide.md .claude/commands/sync-status.md"

BLOCK_START='<!-- continuum:start -->'
BLOCK_END='<!-- continuum:end -->'

# Print CLAUDE.md with the Continuum block removed (and the blank line before it).
strip_block() {
  awk -v s="$BLOCK_START" -v e="$BLOCK_END" '
    { line[NR] = $0 }
    END {
      m = 0
      for (i = 1; i <= NR; i++) {
        if (line[i] == s) {
          while (i <= NR && line[i] != e) i++
          if (m > 0 && out[m] == "") m--
          continue
        }
        out[++m] = line[i]
      }
      for (i = 1; i <= m; i++) print out[i]
    }' "$1"
}

install_claude_block() {
  local block new
  block=$(render "$T/CLAUDE.block.md")
  if [ ! -f CLAUDE.md ]; then
    { printf '# Instructions for Claude\n\n'; printf '%s\n' "$block"; } | write_file CLAUDE.md
    report created CLAUDE.md
    return
  fi
  if grep -qxF "$BLOCK_START" CLAUDE.md; then
    if ! grep -qxF "$BLOCK_END" CLAUDE.md; then
      report skipped CLAUDE.md "has a start marker but no end marker; fix it by hand"
      return
    fi
    # Replace the existing block in place.
    new=$(awk -v s="$BLOCK_START" -v e="$BLOCK_END" -v f="$TMP_BLOCK" '
      $0 == s { while ((getline line < f) > 0) print line; skip = 1; next }
      skip && $0 == e { skip = 0; next }
      skip { next }
      { print }' CLAUDE.md; printf x)
    new=${new%x}
    local old
    old=$(cat CLAUDE.md; printf x); old=${old%x}
    if [ "$new" = "$old" ]; then
      report unchanged CLAUDE.md
    else
      printf '%s' "$new" | write_file CLAUDE.md
      report updated CLAUDE.md "Continuum block"
    fi
  else
    { cat CLAUDE.md; [ -z "$(tail -c1 CLAUDE.md)" ] || echo; echo; printf '%s\n' "$block"; } > "$TMP_BLOCK.new"
    write_file CLAUDE.md < "$TMP_BLOCK.new"
    report updated CLAUDE.md "added the Continuum block at the end"
  fi
}

GITIGNORE_LINES=".claude/settings.local.json
.env
.env.*
!.env.example"

# Keep the bash hooks LF on every checkout: with CRLF (git on Windows) they fail in Git Bash.
GITATTRIBUTES_LINES=".claude/hooks/*.sh text eol=lf"

# append_missing_lines file comment lines: add the lines that are not there yet, under a comment.
append_missing_lines() {
  local file=$1 comment=$2 lines=$3 missing="" line
  while IFS= read -r line; do
    [ -f "$file" ] && tr -d '\r' < "$file" | grep -qxF -- "$line" && continue
    missing="$missing$line
"
  done <<EOF
$lines
EOF
  if [ -z "$missing" ]; then report unchanged "$file"; return; fi
  local action=updated
  [ -f "$file" ] || action=created
  if [ "$DRY" = false ]; then
    local prefix=""
    if [ -s "$file" ]; then
      [ -n "$(tail -c1 "$file")" ] && prefix="
"
      prefix="$prefix
"
    fi
    printf '%s# %s\n%s' "$prefix" "$comment" "$missing" >> "$file"
  fi
  report "$action" "$file" "$(printf '%s' "$missing" | paste -sd ' ' -)"
}

install_gitignore() {
  append_missing_lines .gitignore "Continuum: never commit local settings or secrets" "$GITIGNORE_LINES"
  append_missing_lines .gitattributes "Continuum: hook scripts must keep LF line endings" "$GITATTRIBUTES_LINES"
}

# Set a string value in the existing config (only keys that are already there).
cfg_set() { # key value
  [ "$DRY" = true ] && return 0
  sed -E "s#(\"$1\"[[:space:]]*:[[:space:]]*\")[^\"]*\"#\\1$2\"#" "$CONFIG" > "$CONFIG.tmp" && mv "$CONFIG.tmp" "$CONFIG"
}

install_config() {
  if [ -f "$CONFIG" ]; then
    local cur notes=""
    cur=$(cfg_get version)
    if [ "$cur" != "$VERSION" ] && { [ "$UPDATE" = true ] || [ "$FORCE" = true ]; }; then
      cfg_set version "$VERSION"; notes="version $cur -> $VERSION"
    fi
    if [ -n "$SHELL_EXPLICIT" ] && [ "$(cfg_get shell)" != "$SHELL_KIND" ]; then
      cfg_set shell "$SHELL_KIND"; notes="${notes:+$notes, }shell -> $SHELL_KIND"
    fi
    if [ -n "$DOCS_EXPLICIT" ] && [ "$(cfg_get docsDir)" != "$DOCS_DIR" ]; then
      cfg_set docsDir "$DOCS_DIR"; notes="${notes:+$notes, }docsDir -> $DOCS_DIR"
    fi
    if [ -n "$notes" ]; then report updated "$CONFIG" "$notes; your other settings kept"
    else report unchanged "$CONFIG"; fi
    return
  fi
  tr -d '\r' < "$T/$CONFIG" | sed -E -e "s#(\"docsDir\"[[:space:]]*:[[:space:]]*\")[^\"]*\"#\\1$DOCS_DIR\"#" \
         -e "s#(\"shell\"[[:space:]]*:[[:space:]]*\")[^\"]*\"#\\1$SHELL_KIND\"#" \
         | write_file "$CONFIG"
  report created "$CONFIG"
}

# ---------- uninstall ----------
if [ "$UNINSTALL" = true ]; then
  for f in $ENGINE_FILES "$CONFIG"; do
    if [ -f "$f" ]; then
      [ "$DRY" = true ] || rm -f "$f"
      report removed "$f"
    fi
  done
  [ "$DRY" = true ] || rmdir .claude/hooks .claude/commands 2>/dev/null || true
  apply_settings uninstall
  if [ -f CLAUDE.md ] && grep -qxF "$BLOCK_START" CLAUDE.md && grep -qxF "$BLOCK_END" CLAUDE.md; then
    if [ "$DRY" = false ]; then
      strip_block CLAUDE.md > CLAUDE.md.continuum-tmp && mv CLAUDE.md.continuum-tmp CLAUDE.md
      if [ "$(tr -d ' \n\r\t' < CLAUDE.md)" = "#InstructionsforClaude" ] || [ ! -s CLAUDE.md ]; then
        rm -f CLAUDE.md
      fi
    fi
    report removed "CLAUDE.md block"
  fi
  [ "$DRY" = true ] || rmdir .claude 2>/dev/null || true
  echo
  echo "Kept: PROGRESS.md, $DOCS_DIR/ and the .gitignore/.gitattributes lines (your content). Delete them by hand if you want."
  [ "$CHANGES" -gt 0 ] && [ "$DRY" = false ] && echo "Next: review with git status, then commit."
  exit 0
fi

# ---------- install / update ----------
[ -n "$TMP" ] || { TMP=$(mktemp -d 2>/dev/null || mktemp -d -t continuum) || die "cannot create a temp folder"; }
TMP_BLOCK="$TMP/claude-block.md"
render "$T/CLAUDE.block.md" > "$TMP_BLOCK"

remote=$(cfg_get remote); remote=${remote:-origin}
git remote 2>/dev/null | grep -qx "$remote" || echo "  warning    no git remote named '$remote': sync between devices needs one (git remote add $remote <url>)"

for f in $ENGINE_FILES; do
  case "$f" in *.sh) install_engine_file "$f" exec ;; *) install_engine_file "$f" ;; esac
done
install_config
apply_settings install
install_claude_block
if [ "$NO_DOCS" = false ]; then
  install_user_file PROGRESS.md PROGRESS.md
  install_user_file docs/README.md "$DOCS_DIR/README.md"
  install_user_file docs/open-questions.md "$DOCS_DIR/open-questions.md"
  install_user_file docs/decisions/README.md "$DOCS_DIR/decisions/README.md"
  install_user_file docs/decisions/TEMPLATE.md "$DOCS_DIR/decisions/TEMPLATE.md"
  install_user_file docs/log/README.md "$DOCS_DIR/log/README.md"
fi
install_gitignore

echo
if [ "$DRY" = true ]; then
  echo "Dry run: $CHANGES change(s) would be made. Run again without --dry-run to apply."
elif [ "$CHANGES" -eq 0 ]; then
  echo "Continuum $VERSION is already installed. Nothing changed."
else
  echo "Continuum $VERSION installed ($CHANGES change(s)). Next:"
  echo "  1. Review: git status"
  echo "  2. Commit and push: git add -A && git commit -m \"Add Continuum\" && git push"
  echo "  3. Open the project in Claude Code and accept the project hooks when asked."
fi
exit 0
