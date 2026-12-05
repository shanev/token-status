# token-status

Live plan-usage bars for **Claude Code**, **Codex**, **Grok Build** and **Gemini** (via the Antigravity CLI, `agy`) in a terminal pane.

```
Claude
  5-hour session  ↻ 2h 6m (Wed 17:20)
  ████████████░░░░░│░░░░░░░░░░░░  41.0%
  on pace for ~71% by reset
  Weekly (all models)  ↻ 2d 4h (Fri 20:00)
  ████████████████████│░░░░░░░░░  69.0%
  ▲ at this pace, limit in 2d 3h (Fri 19:00)
Codex
  Weekly  ↻ 23h 28m (Thu 14:42)
  ██░░░░░░░░░░░░░░░░░░░░░░░│░░░░   6.0%
  on pace for ~7% by reset
```

One Python 3 file, standard library only.

## Use

```sh
token-status            # all four, stacked
token-status claude     # or codex / grok / gemini
token-status all 120    # refresh every 120 s (default: 300 for all/claude, 120 for codex/grok/gemini)
```

The `│` on each bar marks how much of that limit's window has passed: usage to
its left is under budget. Below each bar is the projected use at reset, or, if
you're on track to run out, when the limit will be hit at the current rate:
amber while that is still far off, red with ▲ once it is within 24 hours (or
20% of the window, for short windows).

For scripts and agents, `--json` prints once and exits:

```sh
token-status --json            # all providers
token-status --json claude | jq '.claude.limits[] | {label, percent, pace}'
```

Each limit has `label`, `percent`, `resets_at`, `window_seconds` and
`pace` (`elapsed_pct`, `projected_pct`, `hits_limit_at`, `urgent`); each provider has
`note` and `error`.

The script restarts itself when its file changes, so edits show up in running panes.

## Install

```sh
git clone https://github.com/shanev/token-status
cd token-status && ./install.sh
```

This links `token-status` into `~/.local/bin`. If [Herdr](https://herdr.dev) is
installed, it also adds the [usage strip](#herdr-usage-strip-mod) and a
`main-usage` layout that shows it; pick that layout under View › Layout. To
update, run `git pull && ./install.sh`. Run `./install.sh` again after a Herdr
update that changes the `main` layout. Options: `--no-herdr` (CLI only),
`--machine NAME` (see below), `--bin-dir DIR`.

Then sign in to the tools you use (Claude Code, Codex, Grok Build, agy) with
their own sign-in. A provider you don't use just shows an error.

## Agent skill

The optional [token-status skill](skills/token-status/SKILL.md) lets compatible
agents answer questions such as "How much Codex usage do I have left?" and
"Will I run out before reset?" using the CLI's live JSON output.

Install Python 3 and the CLI as described above, and sign in to the providers
you want to check using their own tools. Then install the skill:

```sh
npx skills add shanev/token-status --skill token-status
```

This command requires Node.js/npm and installs the agent instructions; the
CLI itself remains Python-only. From a local checkout, use
`npx skills add . --skill token-status`. Ask your agent to check plan usage;
the skill reports remaining percentages, reset times, pace estimates, and
provider errors. It does not report API billing or exact token counts.

The repository uses the standard `skills/<name>/SKILL.md` layout discovered
by the skills CLI. According to the [skills.sh FAQ](https://skills.sh/docs/faq),
directory listings are driven by installation telemetry, so no separate
submission is required after the skill is published on GitHub.

## Where the numbers come from

Each provider is read with that tool's own login on this machine, from the
same place the tool's own usage screen reads. No tokens are stored or sent
anywhere other than the provider's own server.

| Provider | Login read from | Asks |
|---|---|---|
| Claude | `~/.claude/.credentials.json` | `api.anthropic.com/api/oauth/usage` (Claude Code's `/usage`) |
| Codex | the installed `codex` CLI | `codex app-server` → `account/rateLimits/read` (Codex's `/status`) |
| Grok | the installed `grok` CLI | Grok Build 2: `grok usage --json` (Grok's `/usage`). Grok Build 1: the xAI login in `~/.grok/auth.json` → `cli-chat-proxy.grok.com/v1/billing`, renewed with `grok models` when expired |
| Gemini | the installed `agy` CLI | `agy -p /usage --output-format json` (agy's `/usage`), which makes no model call. Without it: agy's login in `~/.gemini/antigravity-cli/` → `daily-cloudcode-pa.googleapis.com` quota calls, renewed with `agy models` when expired |

None of these are documented public APIs, so they can change without notice.

Gemini shows each of agy's model groups with its weekly and 5-hour limits:
Gemini models, and the third-party models agy serves (Claude, GPT-OSS). A
group's window starts at first use, so it has no reset time until then. If
agy's print mode isn't available, token-status asks Google's quota API, which
gives only the tighter of the two Gemini limits. Set `AGY_HOME` if agy's state
lives somewhere other than `~/.gemini/antigravity-cli`.

Codex, agy and Grok are found on `PATH` first, then in common per-user, npm,
system, and Homebrew install directories on macOS and Linux, so this also works
when a GUI app such as Herdr starts token-status with a minimal `PATH`. For
other install locations (including version-manager installs), set `CODEX_BIN`,
`AGY_BIN` or `GROK_BIN` to the full executable path in the environment that
launches token-status; it takes precedence over automatic discovery.

## Herdr

To bring it up beside the focused pane in [Herdr](https://herdr.dev) 2, bind a key in
`~/.config/herdr-app/keys.json`:

```json
"cmd-shift-u": {"command": "pane.split", "args": {"direction": "right",
  "argv": ["/bin/sh", "-c", "exec \"$HOME/.local/bin/token-status\""]}}
```

Herdr starts the program without your shell's PATH, so the binding uses the
install path. It runs on the machine of the focused pane, so install
token-status there.

### Herdr usage strip (mod)

![The usage strip in Herdr's status bar](docs/usage-strip.png)

`herdr/usage-strip/` is a Herdr 2 mod: a mini bar per limit
(`Claude 5h ▬│ 45% · wk ▬│ 69% ▲ · Fable ▬│ 63% · Codex wk 6% · Grok wk 3% · Gemini 5h 1%`),
colored by pace, with the │ tick at the time elapsed in each window. Limits not yet
used in their window (such as agy's Claude/GPT pools before first use) are left
off the strip and listed in the popup. A limit on
track to run out before it resets turns amber, and red with ▲ once the run-out
is within 24 hours (or 20% of a shorter window). Hover a limit for its reset and projection;
click the strip for a details popup (Esc closes it) with Refresh and Open panel.
It runs `token-status --json` every 5 minutes.

`./install.sh` installs it. By default the strip runs token-status on the
machine running Herdr. If your tools are signed in on another machine, give its
name from `hc machine ls`: `./install.sh --machine NAME` (`--machine local` switches
back). Later runs keep the machine you chose.

Herdr's own layouts are read-only, so the installer writes
`~/.config/herdr-app/layouts/main-usage.json`: Herdr's current `main` with the
strip in the row under the panes, which grows from 8 to 28 px. Rerunning it rebuilds
that layout from Herdr's latest `main`; if you changed it by hand, the old file is
kept beside it as a dated `.bak`.

<details>
<summary>By hand</summary>

```sh
cp -r herdr/usage-strip ~/.config/herdr-app/mods/
herdr-app check ~/.config/herdr-app/mods/usage-strip
herdr-app do layout.clone '{"name":"main","as":"main-usage"}'
```

Set `MACHINE` at the top of the copied `main.js` to a name from `hc machine ls`,
or leave it `null` for the machine running Herdr. In
`~/.config/herdr-app/layouts/main-usage.json`, give the work column's empty
`work-bottom` row (Herdr 0.1.19+) the strip:

```json
{ "id": "work-bottom", "type": "row", "size": { "px": 28 }, "children": [
  { "id": "usage", "type": "block", "size": { "weight": 1 },
    "content": { "mod": "usage-strip", "props": { "bare": true } } } ] }
```

`bare` drops the strip's own background and top border so it sits in the
window chrome under the panes. On Herdr 0.1.18 and older, put it in the status
row instead, without `bare`:

```json
{ "type": "row", "id": "statusbar", "size": { "px": 28 }, "children": [
  { "type": "block", "id": "status", "size": { "weight": 1 }, "content": { "mod": "workspace-status" } },
  { "type": "block", "id": "usage", "size": { "weight": 2 }, "content": { "mod": "usage-strip" } } ] }
```

The strip right-aligns itself. On 0.1.18 and older, to drop the status bar's command-palette hint,
`herdr-app do mod.clone '{"name":"workspace-status","as":"workspace-status-lite"}'`,
delete the last two `.child(...)` lines of its `render()` (the spacer and the
hint), and point the `status` block at `workspace-status-lite`.

</details>
