#!/usr/bin/env sh
# kairos-lib.sh — primitives shared by kairos-diff.sh and kairos-gate-receipt.sh.
#
# These two scripts MUST agree, byte for byte, on two things: the digest of a tree's
# pending change set, and where that tree's state lives. If they drift, a scope token
# minted by one is unfindable by the other, and every receipt write fails closed for a
# reason no one can see. That is why this file exists rather than two copies.
#
# Sourced, never executed. POSIX sh, no bashisms.

# ---------------------------------------------------------------- primitives

_die() { printf 'kairos: %s\n' "$1" >&2; exit 64; }

_sha256() {
  if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1
  elif command -v shasum   >/dev/null 2>&1; then shasum -a 256 | cut -d' ' -f1
  else _die "no sha256sum or shasum on PATH"; fi
}

_now() { date -u +%Y-%m-%dT%H:%M:%SZ; }

# JSON string escape, for values we build by hand.
_esc() {
  printf '%s' "$1" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g' -e 's/\t/\\t/g' \
    | awk 'BEGIN{ORS=""} NR>1{print "\\n"} {print}'
}

# Repo top-level of a directory, or empty.
_toplevel() { git -C "$1" rev-parse --show-toplevel 2>/dev/null; }

# The workspace a caller named: its repository's root, or — multi-repo layouts, where the
# root spec sits in a plain directory above the repositories — that directory itself.
_workspace() {
  _ws=$(_toplevel "$1") && [ -n "$_ws" ] && { printf '%s' "$_ws"; return 0; }
  [ -n "$1" ] && [ -f "$1/spec.md" ] && ( cd "$1" && pwd -P )
}

# Is this a Kairos workspace? A root spec.md carrying the root-spec signature.
_is_kairos_tree() {
  [ -f "$1/spec.md" ] || return 1
  grep -q '^- \*\*project_name\*\*:' "$1/spec.md" 2>/dev/null
}

# A scalar field of the root spec, or empty. The format is fixed by docs/reference/spec.md:
#   - **project_management_dir**: project-management
# Only the first match counts — a spec that declares a field twice has a bigger problem
# than which one we read.
_spec_field() {          # _spec_field <tree> <field>
  [ -f "$1/spec.md" ] || return 1
  sed -n "s/^- \*\*$2\*\*:[[:space:]]*//p" "$1/spec.md" 2>/dev/null \
    | head -n1 | tr -d '\r' | sed -e 's/[[:space:]]*$//' -e 's/^`//' -e 's/`$//'
}

# The services a root spec declares, one "name<TAB>path" per line, read from the
# `## Services` table by its header row (the column order is not fixed).
_services() {            # _services <tree>
  [ -f "$1/spec.md" ] || return 0
  awk -F'|' '
    function trim(s) { gsub(/^[ \t`]+|[ \t`\r]+$/, "", s); return s }
    /^## /            { on = ($0 ~ /^## Services/); hdr = 0; next }
    on && /^[ \t]*\|/ {
      if (!hdr) { for (i = 1; i <= NF; i++) { c = tolower(trim($i)); if (c == "name") n = i; if (c == "path") q = i }
                  hdr = 1; next }
      if ($0 ~ /^[ \t]*\|[ \t:|-]+$/ || !n || !q) next
      if (trim($n) != "") printf "%s\t%s\n", trim($n), trim($q)
    }' "$1/spec.md" 2>/dev/null
}

# A service path as git prints paths: no "./" prefix, no trailing slash, "" for the root.
_norm_path() {
  _np=${1#./}; _np=${_np%/}
  case "$_np" in .) _np="" ;; esac
  printf '%s' "$_np"
}

# A scalar field of one service's spec, or empty.
_service_field() {       # _service_field <tree> <service path> <field>
  _vf_p=$(_norm_path "$2")
  _spec_field "$1${_vf_p:+/$_vf_p}" "$3"
}

_is_true() { case "$1" in [Tt][Rr][Uu][Ee]|[Tt][Rr][Uu][Ee][[:space:]]*) return 0 ;; esac; return 1; }

# Does any declared service opt in to the security review? The root spec counts too: a
# single-service workspace has one file for both.
_security_opted_in() {   # _security_opted_in <tree>
  _is_true "$(_spec_field "$1" security_review)" && return 0
  while IFS='	' read -r _so_n _so_p; do
    [ -n "$_so_n" ] || continue
    _is_true "$(_service_field "$1" "$_so_p" security_review)" && return 0
  done <<EOF
$(_services "$1")
EOF
  return 1
}

_pm_dir() {              # <tree> → the project-management directory
  _pd=$(_spec_field "$1" project_management_dir) || _pd=""
  _pd=$(_norm_path "$_pd")
  printf '%s' "${_pd:-project-management}"
}

# Where one service's documentation pages live: its docs_dir, or docs/reference under its
# path. Empty when the declared value is the repository root or leaves it — a docs_dir of
# "." would turn every Markdown file into documentation, and exempt it from the gates.
_docs_dir() {            # _docs_dir <tree> <service path> [<ref>]
  _dd_p=$(_norm_path "$2")
  if [ -n "${3:-}" ]; then
    _dd=$(git -C "$1" show "$3:${_dd_p:+$_dd_p/}spec.md" 2>/dev/null \
          | sed -n 's/^- \*\*docs_dir\*\*:[[:space:]]*//p' | head -n1 | tr -d '\r`' | sed 's/[[:space:]]*$//')
  else _dd=$(_service_field "$1" "$2" docs_dir); fi
  [ -n "$_dd" ] || _dd="${_dd_p:+$_dd_p/}docs/reference"
  case "$_dd" in /*|..|../*|*/..|*/../*) return 0 ;; esac
  _norm_path "$_dd"
}

# Every declared service's docs dir, one per line. The gates pass a <ref>: docs_dir decides
# what is exempt, so a commit must not be able to move it and profit from it at once.
_docs_dirs() {           # _docs_dirs <tree> [<ref>]
  _services "$1" | while IFS='	' read -r _ds_n _ds_p; do
    _ds_d=$(_docs_dir "$1" "$_ds_p" "${2:-}"); [ -n "$_ds_d" ] && printf '%s\n' "$_ds_d"
  done
}

_under_any() {           # <path> <newline-separated dirs>
  while IFS= read -r _ua_d; do
    [ -n "$_ua_d" ] || continue
    case "$1" in "$_ua_d"/*) return 0 ;; esac
  done <<EOF
$2
EOF
  return 1
}

# Where this tree's receipts, tokens and log live. Keyed by absolute path, named for
# readability. State lives OUTSIDE the repository: `close-story` commits with `git add -A`,
# so in-tree state would be committed — and an untracked receipt would enter the very
# digest it certifies, making the digest depend on itself.
_state_dir() {
  _sd_tree="$1"
  _sd_root="${KAIROS_STATE_DIR:-${XDG_STATE_HOME:-$HOME/.local/state}/kairos}"
  _sd_key=$(printf '%s' "$_sd_tree" | _sha256 | cut -c1-12)
  printf '%s/%s-%s' "$_sd_root" "$(basename "$_sd_tree")" "$_sd_key"
}

# ---------------------------------------------------------------- the digest
#
# A content digest of everything that differs from HEAD, including untracked files.
#
# It must be INVARIANT UNDER `git add`: the gates run before staging, the verifier runs
# after it. So it is computed over the union of (differs-from-HEAD) and (untracked),
# which `git add` moves between but never changes. --no-renames keeps it independent of
# rename-detection thresholds. Gitignored files are excluded, so build output and this
# script's own state cannot perturb it.

_changed_paths() {
  {
    git -C "$1" -c core.quotePath=false diff HEAD --name-only --no-renames 2>/dev/null
    git -C "$1" -c core.quotePath=false ls-files --others --exclude-standard 2>/dev/null
  } | LC_ALL=C sort -u | grep -v '^$'
}

_digest() {
  _dg_tree="$1"
  _dg_tmp=$(mktemp -d) || _die "mktemp failed"

  _changed_paths "$_dg_tree" > "$_dg_tmp/paths"

  : > "$_dg_tmp/exist"; : > "$_dg_tmp/gone"
  while IFS= read -r p; do
    if [ -f "$_dg_tree/$p" ]; then printf '%s\n' "$p" >> "$_dg_tmp/exist"
    else printf '%s\n' "$p" >> "$_dg_tmp/gone"; fi
  done < "$_dg_tmp/paths"

  {
    if [ -s "$_dg_tmp/exist" ]; then
      git -C "$_dg_tree" hash-object --stdin-paths < "$_dg_tmp/exist" > "$_dg_tmp/shas" 2>/dev/null
      paste -d' ' "$_dg_tmp/shas" "$_dg_tmp/exist"
    fi
    [ -s "$_dg_tmp/gone" ] && sed 's/^/deleted /' "$_dg_tmp/gone"
  } | LC_ALL=C sort | _sha256

  rm -rf "$_dg_tmp"
}

# ---------------------------------------------------------------- scope tokens
#
# The token is what turns a receipt from an assertion into evidence. `kairos-diff.sh`
# mints one when it produces a scope, prints it at the head of the injected diff, and
# records it here. `--write` refuses a `passed` receipt whose token it cannot find.
#
# Honest about what this is: a gate that never held a Kairos artefact cannot produce a
# receipt. A model determined to lie could still copy the nonce out of the diff without
# reading it. This kills the measured failure — the accident — not a deliberate forgery.

_pending_dir() { printf '%s/pending' "$(_state_dir "$1")"; }

_nonce() {
  if [ -r /dev/urandom ] && command -v od >/dev/null 2>&1; then
    od -An -tx1 -N16 /dev/urandom 2>/dev/null | tr -d ' \n'
  else
    printf '%s-%s-%s' "$(_now)" "$$" "${RANDOM:-0}" | _sha256 | cut -c1-32
  fi
}

# Record a freshly minted nonce for <tree> against <digest>.
_token_add() {
  _ta_dir=$(_pending_dir "$1")
  mkdir -p "$_ta_dir" 2>/dev/null || return 1
  printf '%s\n' "$3" >> "$_ta_dir/$2.tokens" 2>/dev/null || return 1
  # Tokens are worthless once the content moves under them; a digest that has not been
  # touched in a week is not coming back. Bounded, and never fatal.
  find "$_ta_dir" -maxdepth 1 -name '*.tokens' -mtime +7 -exec rm -f {} \; 2>/dev/null || true
  return 0
}

# Does <nonce> exist for <tree> at <digest>? Exact whole-line match.
_token_has() {
  _th_f="$(_pending_dir "$1")/$2.tokens"
  [ -f "$_th_f" ] || return 1
  grep -qxF "$3" "$_th_f" 2>/dev/null
}
