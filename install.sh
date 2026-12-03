#!/bin/sh
# Install or update token-status, and the Herdr usage strip if Herdr is here.
# Rerun after `git pull` or a Herdr update; it is safe to run again.
#
#   ./install.sh                     CLI, plus the Herdr mod and layout if Herdr is installed
#   ./install.sh --no-herdr          CLI only
#   ./install.sh --machine NAME      the strip runs token-status on that machine (from `hc machine ls`)
#   ./install.sh --bin-dir DIR       link the CLI into DIR (default ~/.local/bin)
set -eu

REPO=$(cd "$(dirname "$0")" && pwd)
BIN_DIR="$HOME/.local/bin"
HERDR=auto
MACHINE=keep

while [ $# -gt 0 ]; do
  case "$1" in
    --no-herdr) HERDR=no ;;
    --machine) MACHINE="$2"; shift ;;
    --machine=*) MACHINE="${1#*=}" ;;
    --bin-dir) BIN_DIR="$2"; shift ;;
    --bin-dir=*) BIN_DIR="${1#*=}" ;;
    -h|--help) sed -n '2,8p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "install.sh: unknown option $1 (see --help)" >&2; exit 2 ;;
  esac
  shift
done

command -v python3 >/dev/null 2>&1 || { echo "install.sh: token-status needs python3" >&2; exit 1; }

# ---------- CLI ----------
mkdir -p "$BIN_DIR"
ln -sf "$REPO/token-status" "$BIN_DIR/token-status"
chmod +x "$REPO/token-status"
echo "✓ linked $BIN_DIR/token-status -> $REPO/token-status"
case ":$PATH:" in *":$BIN_DIR:"*) ;; *) echo "  note: $BIN_DIR is not on your PATH" ;; esac

# ---------- Herdr ----------
HERDR_HOME="${HERDR_APP_HOME:-$HOME/.config/herdr-app}"
if [ "$HERDR" = no ]; then exit 0; fi
if [ ! -d "$HERDR_HOME" ]; then
  echo "· Herdr not found ($HERDR_HOME); skipped the usage strip"
  exit 0
fi

HERDR_HOME="$HERDR_HOME" REPO="$REPO" MACHINE="$MACHINE" BIN_DIR="$BIN_DIR" python3 - <<'PY'
import json, os, re, shutil, subprocess, time

home, repo, machine, bin_dir = (os.environ[k] for k in ("HERDR_HOME", "REPO", "MACHINE", "BIN_DIR"))
mod_dir = os.path.join(home, "mods", "usage-strip")
src = open(os.path.join(repo, "herdr", "usage-strip", "main.js")).read()

# The mod is a copy: keep the MACHINE an earlier install (or the user) chose, unless --machine is given.
if machine == "keep":
    machine_line = None
    try:
        m = re.search(r"^const MACHINE = .*;$", open(os.path.join(mod_dir, "main.js")).read(), re.M)
        machine_line = m.group(0) if m else None
    except OSError:
        pass
else:
    machine_line = "const MACHINE = null;" if machine in ("", "null", "local") else f"const MACHINE = {json.dumps(machine)};"
if machine_line:
    src = re.sub(r"^const MACHINE = .*;$", lambda _: machine_line, src, count=1, flags=re.M)
# Herdr starts the strip's command without your shell's PATH, so point it at the install dir.
src = src.replace('exec "$HOME/.local/bin/token-status" --json',
                  f'exec "{bin_dir}/token-status" --json' if bin_dir != os.path.expanduser("~/.local/bin")
                  else 'exec "$HOME/.local/bin/token-status" --json')
shutil.copytree(os.path.join(repo, "herdr", "usage-strip"), mod_dir, dirs_exist_ok=True)
open(os.path.join(mod_dir, "main.js"), "w").write(src)
where = re.search(r"^const MACHINE = (.*);$", src, re.M).group(1)
print(f"✓ installed the usage-strip mod ({mod_dir}); token-status runs on " + ("this machine" if where == "null" else where))

# A layout of your own: Herdr's shipped `main` plus the strip. Herdr's own layouts are read-only.
layouts = os.path.join(home, "layouts")
main_path = os.path.join(layouts, "main.json")
out_path = os.path.join(layouts, "main-usage.json")
try:
    layout = json.load(open(main_path))
except (OSError, ValueError):
    print(f"· no shipped main layout at {main_path}; open Herdr once, then rerun ./install.sh")
    raise SystemExit(0)

strip = {"id": "usage", "type": "block", "size": {"weight": 1},
         "content": {"mod": "usage-strip", "props": {"bare": True}}}

def find(node, id_):
    if node.get("id") == id_:
        return node
    for c in node.get("children") or []:
        hit = find(c, id_)
        if hit:
            return hit

bottom, status = find(layout, "work-bottom"), find(layout, "status")
if bottom is not None:            # Herdr 0.1.19+: an empty row under the panes
    bottom["size"] = {"px": 28}
    bottom["children"] = [strip]
    placed = "in the row under the panes"
elif status is not None:          # older Herdr: share the status row
    strip["content"]["props"] = {}
    strip["size"] = {"weight": 2}
    inner = {**{k: v for k, v in status.items() if k != "size"}, "size": {"weight": 1}}
    row = {"id": "statusbar", "type": "row", "size": status.get("size") or {"px": 28}, "children": [inner, strip]}
    status.clear(); status.update(row)
    placed = "beside the status bar"
else:
    print("· this Herdr's main layout has no place this installer knows for the strip;"
          " see the README to add it by hand")
    raise SystemExit(0)

try:
    version = subprocess.run(["herdr-app", "--version"], capture_output=True, text=True, timeout=10).stdout.split()[-1]
except Exception:
    version = None
layout = {"id": layout.get("id", "root"), "cloned_from": {"name": "main", **({"version": version} if version else {})},
          **{k: v for k, v in layout.items() if k not in ("id", "cloned_from")}}

if os.path.exists(out_path):
    old = json.load(open(out_path))
    if old != layout:
        bak = os.path.join(home, f"main-usage.json.bak-{time.strftime('%Y%m%d-%H%M%S')}")
        shutil.copy2(out_path, bak)
        print(f"  kept your previous main-usage layout as {bak}")
json.dump(layout, open(out_path, "w"), indent=2)
print(f"✓ wrote the main-usage layout ({out_path}): Herdr's main with the strip {placed}")
print("  pick it under View › Layout › main-usage")
PY
