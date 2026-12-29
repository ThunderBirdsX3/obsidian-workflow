#!/usr/bin/env bash
# obsidian-workflow — context hook. Tells an AI front-end which ow rules and vault docs
# apply to a code change made without any ow-* command. It never blocks anything.
#
#   ow-context-hook.sh --file <path>...   plain text, for any agent to run itself
#   ow-context-hook.sh                    hook mode: hook JSON on stdin (Claude Code,
#                                         Codex CLI, Gemini CLI), context JSON on stdout
#
# Hook mode always exits 0 and never emits a decision. Off switch: OW_CONTEXT_HOOK=off
[ "${OW_CONTEXT_HOOK:-}" = off ] && exit 0

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." 2>/dev/null && pwd -P)" || exit 0
[ -f "$ROOT/.ow.yml" ] || exit 0
command -v python3 >/dev/null 2>&1 || exit 0

# Prints repo-relative paths, one per line; drops anything outside the repo.
relpaths() { # <base-dir> <path>...
  python3 - "$ROOT" "$@" <<'PY'
import os, sys
root, base = os.path.realpath(sys.argv[1]), sys.argv[2]
for p in sys.argv[3:]:
    rel = os.path.relpath(os.path.realpath(os.path.join(base, p)), root)
    if rel != "." and not rel.startswith(".."):
        print(rel.replace(os.sep, "/"))
PY
}

load_vault() {
  OW_PATHS_ENV="$(OW_ROOT="$ROOT" bash "$ROOT/scripts/ow-paths.sh" --shell 2>/dev/null)" || return 1
  eval "$OW_PATHS_ENV"
  [ -n "${VAULT_ABS:-}" ]
}

core_rules() {
  local r
  cat <<EOF
obsidian-workflow (ow) applies to code changes in this repository, with or without an ow-* command.
- Vault-first: the docs in ${VAULT_ABS#"$ROOT"/} that relate to the task are read before code is written.
- Verify against the vault, not only the code: a change is compared with the spec docs before the task is reported done. A mismatch is reported to the user. Spec docs are not edited to match unless the user asks.
- Plan and implement are separate: ow-plan never edits code.
- Log everything: the report states what changed and what was actually run. No test is called passed unless it ran.
- ow commands are optional. Nothing is blocked.
EOF
  for r in "$ROOT"/.ow/rules/*.md; do
    [ -f "$r" ] && [ "${r##*/}" != README.md ] && printf 'Project rule, read before editing its area: %s\n' "${r#"$ROOT"/}"
  done
  [ -n "${DS_DIR:-}" ] && [ -d "$DS_DIR" ] &&
    printf 'UI work also reads DS-Tokens, DS-Components, DS-Patterns, DS-Accessibility in %s\n' "${DS_DIR#"$ROOT"/}"
  printf 'Vault docs for a file: bash scripts/ow-context-hook.sh --file <path>\n'
}

# Spec folders only: logs (80/85/90/95) are history, not the current truth.
find_docs() { # <needle>
  local d dirs=()
  for d in "$PRD_DIR" "$FEAT_DIR" "$ROLE_DIR" "$FN_DIR" "$PHASE_DIR" "$FLOW_DIR" "$REF_DIR"; do
    [ -d "$d" ] && dirs+=("$d")
  done
  [ ${#dirs[@]} -gt 0 ] && grep -rlF --include='*.md' -- "$1" "${dirs[@]}" 2>/dev/null | head -5
}

file_note() { # <repo-relative path>
  local rel="$1" docs how="" d sub=""
  # only when such a doc exists, so a single-repo project pays nothing
  compgen -G "$REF_DIR/REF-Submodule-*.md" >/dev/null &&
    sub="$(OW_ROOT="$ROOT" OW_PATHS="$OW_PATHS_ENV" bash "$ROOT/scripts/ow-vault-submodules.sh" --doc-for "$rel" 2>/dev/null)" &&
    [ -n "$sub" ] && printf 'ow: submodule doc: %s\n' "$sub"
  docs="$(find_docs "$rel")"
  [ -n "$docs" ] || { docs="$(find_docs "${rel##*/}")"; how=" (matched by file name only)"; }
  if [ -z "$docs" ]; then
    printf 'ow: no vault spec doc mentions %s. Search %s by feature name; if there is none, tell the user there is no spec to verify against.\n' \
      "$rel" "${VAULT_ABS#"$ROOT"/}"
    return
  fi
  printf 'ow: %s is referenced by these vault docs%s:\n' "$rel" "$how"
  while IFS= read -r d; do printf -- '- %s\n' "${d#"$ROOT"/}"; done <<<"$docs"
  printf 'The change is compared with them before the task is reported done; match or mismatch is reported to the user.\n'
}

# False for files ow itself manages: the vault and .ow/.
is_code() {
  case "$ROOT/$1" in
    "$VAULT_ABS"/* | "$ROOT"/.ow/*) return 1 ;;
  esac
}

# ── manual mode ──
if [ "${1:-}" = --file ]; then
  shift
  load_vault || { echo "ow: cannot resolve the vault (check .ow.yml)" >&2; exit 1; }
  core_rules
  while IFS= read -r rel; do
    [ -n "$rel" ] && is_code "$rel" && file_note "$rel"
  done < <(relpaths "$PWD" "$@")
  exit 0
fi

# ── hook mode ──
# line 1: event · line 2: session id · line 3: cwd · rest: edited paths
input="$(python3 -c '
import json, re, sys
d = json.load(sys.stdin)
t = d.get("tool_input") or {}
paths = [t[k] for k in ("file_path", "notebook_path") if isinstance(t.get(k), str)]
cmd = t.get("command")
if isinstance(cmd, str):  # Codex apply_patch carries the paths inside the patch text
    paths += re.findall(r"^\*\*\* (?:Add File|Update File|Delete File|Move to): (.+?)\s*$", cmd, re.M)
print(d.get("hook_event_name", ""))
print(re.sub(r"[^A-Za-z0-9_-]", "", str(d.get("session_id", ""))))
print(d.get("cwd") or "")
print("\n".join(paths))
' 2>/dev/null)" || exit 0

{
  IFS= read -r event
  IFS= read -r session
  IFS= read -r cwd
  paths=()
  while IFS= read -r p; do [ -n "$p" ] && paths+=("$p"); done
} <<<"$input"

marks=""
[ -n "$session" ] && marks="${TMPDIR:-/tmp}/ow-context-hook/$session"

out=""
if [ "$event" = SessionStart ]; then
  [ -n "$marks" ] && rm -rf "$marks"
  load_vault || exit 0
  out="$(core_rules)"
else
  [ ${#paths[@]} -gt 0 ] || exit 0
  loaded=0
  while IFS= read -r rel; do
    [ -n "$rel" ] || continue
    mark=""
    [ -n "$marks" ] && mark="$marks/$(printf '%s' "$rel" | cksum | tr ' ' '-')"
    [ -n "$mark" ] && [ -e "$mark" ] && continue
    [ $loaded -eq 1 ] || { load_vault || exit 0; loaded=1; }
    is_code "$rel" || continue
    out+="$(file_note "$rel")"$'\n'
    [ -n "$mark" ] && mkdir -p "$marks" 2>/dev/null && : >"$mark"
  done < <(relpaths "${cwd:-$ROOT}" "${paths[@]}")
fi

[ -n "$out" ] || exit 0
OW_EVENT="$event" OW_OUT="$out" python3 -c '
import json, os
print(json.dumps({"hookSpecificOutput": {"hookEventName": os.environ["OW_EVENT"],
                                         "additionalContext": os.environ["OW_OUT"]}}, ensure_ascii=False))
'
exit 0
