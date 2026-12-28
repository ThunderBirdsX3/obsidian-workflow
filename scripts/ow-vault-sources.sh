#!/usr/bin/env bash
# obsidian-workflow — vault source report: what the vault does not cover, and what went stale
#
#   ow-vault-sources.sh --inventory [path...]  existing documents that no vault note refers to
#   ow-vault-sources.sh --stale [note...]      notes whose derived_from source changed or is missing
#
# Report only: it never edits, imports or blocks. Frontmatter contract (derived_from,
# verified_at, verified_against): .ow/commands/_shared/vault-doc-style.md § Provenance.
#
# --inventory  "Refers to" = a note in 00-Index … 70-Reference contains the document's path, or
#              the shortest ending of that path no other document shares (so a relative link
#              counts, and a bare "README.md" does not cover every README). Plans, fix-logs, test
#              plans and handoffs are history: a mention there is not coverage.
#              Hidden folders and ow's own files are left out. Submodules are included.
# --stale      Asks git, in the repository that holds the source, for its last commit date.
#              No commit hash is stored or read from a note. Known limits: day granularity (a
#              change later on the verified_at day is not seen), and a commit date is not a
#              merge date.
#
# Exit: 0 = nothing to report, 1 = findings listed, 2 = could not run
set -uo pipefail
_lib="$(dirname "${BASH_SOURCE[0]}")/ow-yq.sh"; [ -f "$_lib" ] && . "$_lib" || true

MODE="${1:-}"
case "$MODE" in
  --inventory|--stale) shift ;;
  *) sed -n '4,5s/^# *//p' "$0"; [ "$MODE" = --help ] || [ "$MODE" = -h ]; exit $(( $? * 2 )) ;;
esac
command -v python3 >/dev/null 2>&1 || { echo "FATAL: python3 not found" >&2; exit 2; }

env="$(bash "$(dirname "${BASH_SOURCE[0]}")/ow-paths.sh" --shell)" || {
  echo "FATAL: obsidian-workflow resolver missing/failed — run /<prefix>-init" >&2; exit 2; }
eval "$env"
git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1 || { echo "FATAL: $ROOT is not a git repository" >&2; exit 2; }

SPEC_DIRS="$(dirname "$IMPL_STATUS")
$PRD_DIR
$FEAT_DIR
$ROLE_DIR
$FN_DIR
$PHASE_DIR
$FLOW_DIR
$REF_DIR"
LOG_DIRS="$PLAN_DIR
$FIX_DIR
$TEST_DIR
$HANDOFF_DIR"

OW_MODE="$MODE" OW_R="$ROOT" OW_SPEC="$SPEC_DIRS" OW_LOGS="$LOG_DIRS" python3 - "$@" <<'PY'
import collections, datetime, json, os, re, subprocess, sys, unicodedata, urllib.parse

for stream in (sys.stdout, sys.stderr):
    stream.reconfigure(encoding="utf-8", errors="replace")

ROOT = os.path.realpath(os.environ["OW_R"])
SPEC = [os.path.realpath(d) for d in os.environ["OW_SPEC"].splitlines()]
LOGS = [os.path.realpath(d) for d in os.environ["OW_LOGS"].splitlines()]
nfc = lambda s: unicodedata.normalize("NFC", s)  # macOS file names vs typed text
rel = lambda p: os.path.relpath(p, ROOT)


def die(msg):
    print("FATAL: " + msg, file=sys.stderr)
    sys.exit(2)


def inside(path, dirs):
    return any(path == d or path.startswith(d.rstrip(os.sep) + os.sep) for d in dirs)


def git(cwd, *args):
    r = subprocess.run(["git", "-C", cwd, *args], capture_output=True)
    if r.returncode:
        die("git %s: %s" % (args[0], r.stderr.decode(errors="replace").strip()))
    return r.stdout.decode("utf-8", "surrogateescape")


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        return f.read()


def notes_in(dirs):
    for d in dirs:
        for base, _, files in os.walk(d):
            for f in files:
                if f.endswith(".md"):
                    yield os.path.join(base, f)


def arg_paths():
    out = []
    for a in sys.argv[1:]:
        p = os.path.realpath(a)
        if not os.path.exists(p):
            die("no such path: " + a)
        out.append(p)
    return out


# ── --inventory ──
def inventory():
    only = arg_paths()
    listed = git(ROOT, "ls-files", "-z", "--recurse-submodules")
    listed += git(ROOT, "ls-files", "-z", "--others", "--exclude-standard")
    docs = []
    for p in sorted(set(filter(None, listed.split("\0")))):
        full = os.path.join(ROOT, p)
        if not re.search(r"\.(md|mdx|markdown|rst|adoc|docx|pdf)$", p, re.I) or not os.path.isfile(full):
            continue
        if any(part.startswith(".") for part in p.split("/")) or inside(full, SPEC + LOGS):
            continue
        if p in ("CLAUDE.md", "AGENTS.md", "GEMINI.md"):
            continue
        if p.startswith("templates/") and os.path.exists(os.path.join(ROOT, ".ow", p)):
            continue  # project override of an ow template
        docs.append(p)

    # Every ending of every path; vault notes count too, so a link between two notes that
    # share a file name with a document does not cover the document.
    endings = collections.Counter()
    for p in docs + [rel(n) for n in notes_in(SPEC + LOGS)]:
        parts = nfc(p).split("/")
        endings.update("/".join(parts[i:]) for i in range(len(parts)))

    raw = "\n".join(read(n) for n in notes_in(SPEC))
    text = nfc(raw + "\n" + urllib.parse.unquote(raw) if "%" in raw else raw)  # %20 in Markdown links

    def covered(p):
        parts = nfc(p).split("/")
        tails = ["/".join(parts[i:]) for i in range(len(parts) - 1, -1, -1)]
        tail = next((t for t in tails if endings[t] == 1), None)
        # The full path is also an ending of a longer one: accept it only when not preceded by a folder.
        before = r"(?<![\w.-])\Z" if tail else r"(?:(?<![\w./-])|(?<![\w-])\.{1,2}/)\Z"
        want = tail or tails[-1]
        i = text.find(want)  # str.find + a look at the neighbours: a regex over all notes is ~100x slower
        while i >= 0:
            end = i + len(want)
            if re.search(before, text[max(0, i - 4):i]) and not re.match(r"[\w-]", text[end:end + 1]):
                return True
            i = text.find(want, i + 1)
        return False

    scope = [p for p in docs if not only or inside(os.path.realpath(os.path.join(ROOT, p)), only)]
    missing = [p for p in scope if not covered(p)]
    print("%d of %d existing documents are not referred to by any vault note" % (len(missing), len(scope)))
    for p in missing:
        print("- " + p)
    return bool(missing)


# ── --stale ──
def frontmatter(note):
    """(dict, None) · (None, reason) when it cannot be read · (None, None) when there is no derived_from."""
    m = re.search(r"\A\ufeff?\s*(?:<!--.*?-->\s*)?---[ \t]*\r?\n(.*?)^---[ \t]*\r?$", read(note), re.S | re.M)
    if not m or not re.search(r"^derived_from[ \t]*:", m.group(1), re.M):
        return None, None
    r = subprocess.run(["yq", "-o=json", "."], input=m.group(1).encode(), capture_output=True)
    try:
        d = json.loads(r.stdout)
        return (d, None) if isinstance(d, dict) else (None, "frontmatter is not valid YAML")
    except ValueError:
        return None, "frontmatter is not valid YAML"


TODAY = datetime.date.today().isoformat()
shallow = set()
cache = {}


def last_change(path):
    """(date, how) of the last change; date None = git cannot tell."""
    if path not in cache:
        cwd, name = os.path.split(path)
        name = ":(literal)" + name
        if subprocess.run(["git", "-C", cwd, "rev-parse"], capture_output=True).returncode:
            cache[path] = (None, "")
        elif git(cwd, "status", "--porcelain", "--", name):
            cache[path] = (TODAY, "uncommitted change")
        else:
            has_head = not subprocess.run(["git", "-C", cwd, "rev-parse", "-q", "--verify", "HEAD"],
                                          capture_output=True).returncode
            day = git(cwd, "log", "-1", "--format=%cd", "--date=short", "--", name).strip() if has_head else ""
            cache[path] = (day or None, "last commit " + day)
        if cache[path][0] and git(cwd, "rev-parse", "--is-shallow-repository").strip() == "true":
            shallow.add(git(cwd, "rev-parse", "--show-toplevel").strip())
    return cache[path]


def check(note, d):
    src = d.get("derived_from")
    src = [src] if isinstance(src, str) else src
    if not src:
        return []  # the key is optional: left empty = not used
    if not isinstance(src, list) or not all(isinstance(s, str) for s in src):
        return ["derived_from must be a list of paths"]
    out = []
    against = d.get("verified_against")
    if against not in (None, "code", "runtime", "doc"):
        out.append("verified_against is '%s', expected code, runtime or doc" % against)
    at = d.get("verified_at")
    try:
        at = datetime.date.fromisoformat(str(at)[:10]).isoformat() if at else None
        if at and at > TODAY:
            out.append("verified_at %s is in the future" % at)
            at = None
        elif not at:
            out.append("never verified: no verified_at")
    except ValueError:
        out.append("verified_at '%s' is not a YYYY-MM-DD date" % at)
        at = None
    for s in src:
        path = os.path.normpath(os.path.join(ROOT, s))
        if not inside(path, [ROOT]):
            out.append("outside the repository: " + s)
        elif not os.path.exists(path):
            out.append("missing: %s (moved, deleted, or its submodule is not checked out)" % s)
        else:
            day, how = last_change(path)
            if day is None:
                out.append("cannot check: %s has no git history" % s)
            elif at and day > at:
                out.append("stale: %s (%s, verified %s against %s)" % (s, how, at, against or "unstated"))
    return out


def stale():
    todo = []
    for p in arg_paths() or filter(os.path.isdir, SPEC):
        todo += notes_in([p]) if os.path.isdir(p) else [p]
    checked = bad = 0
    lines = []
    for note in sorted(set(todo)):
        d, err = frontmatter(note)
        if d is None and err is None:
            continue
        checked += 1
        found = [err] if err else check(note, d)
        if found:
            bad += 1
            lines += ["- " + rel(note)] + ["  - " + f for f in found]
    print("%d of %d notes with derived_from need a re-check (%d notes read)" % (bad, checked, len(set(todo))))
    print("\n".join(lines), end="\n" if lines else "")
    for top in sorted(shallow):
        print("note: %s is a shallow clone, so commit dates there can be too new" % top)
    return bool(bad)


try:
    sys.exit(inventory() if os.environ["OW_MODE"] == "--inventory" else stale())
except OSError as e:
    die(str(e))  # exit 1 means findings, so an error must not end as a traceback
PY
