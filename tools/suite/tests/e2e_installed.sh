#!/usr/bin/env bash
# End-to-end smoke: build wheels for suite + telemetry + compact + library + shield + estimate + flightlog
# into a bundle directory, install `luna_app_promptsuite` via `pip install` into a venv,
# then run `install --from`, `init --apply`, `on`, `status --json`, `doctor`, `off`,
# and `uninstall --purge --yes` inside a clean HOME.
set -euo pipefail
here="$(cd "$(dirname "$0")/.." && pwd)"
repo_root="$(cd "$here/../.." && pwd)"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

export HOME="$tmp/home" XDG_DATA_HOME="$tmp/home/.local/share"
unset LUNA_APP_PROMPTSUITE_HOME LUNA_APP_PROMPTSUITE_TELEMETRY_HOME LUNA_APP_PROMPTSUITE_COMPACT_HOME LUNA_APP_PROMPTSUITE_LIBRARY_HOME LUNA_APP_PROMPTSUITE_SHIELD_HOME LUNA_APP_PROMPTSUITE_ESTIMATE_HOME LUNA_APP_PROMPTSUITE_FLIGHTLOG_HOME CLAUDE_CONFIG_DIR COPILOT_HOME
mkdir -p "$HOME"

ver="$(tr -d '[:space:]' < "$repo_root/VERSION")"
bundle="$tmp/luna-app-promptsuite-$ver"
mkdir -p "$bundle"

for mod in suite telemetry compact library shield estimate flightlog; do
  uv build --wheel --out-dir "$bundle" "$repo_root/tools/$mod" >/dev/null
done

# One venv, wheels only: the suite installs the other tools into this same interpreter,
# so hooks can call `<python> -m luna_app_promptsuite_<tool>`; no console-script launchers are created.
python3 -m venv "$tmp/venv"
PY="$tmp/venv/bin/python"
"$PY" -m pip install -q "$bundle"/luna-app-promptsuite-*.whl
python() { "$PY" "$@"; }
python3() { "$PY" "$@"; }

ver_out="$(python -m luna_app_promptsuite --version)"
grep -q "^luna_app_promptsuite $ver" <<<"$ver_out"
info_out="$(python -m luna_app_promptsuite --info --json)"
grep -q '"suite_home"' <<<"$info_out"

python -m luna_app_promptsuite install --from "$bundle" --installer pip >/dev/null
if ls "$tmp/venv/bin" | grep -q '^luna_app_promptsuite'; then echo "console scripts were installed" >&2; exit 1; fi
python -c "import luna_app_promptsuite_telemetry"
python -c "import luna_app_promptsuite_compact"
python -c "import luna_app_promptsuite_library"
python -c "import luna_app_promptsuite_shield"
python -c "import luna_app_promptsuite_estimate"
python -c "import luna_app_promptsuite_flightlog"

python -m luna_app_promptsuite init --apply >/dev/null
test -f "$HOME/.claude/settings.json"
test -f "$HOME/.claude/skills/pl-code-review/SKILL.md"
test -f "$HOME/.copilot/prompts/pl-code-review.prompt.md"

# Recording, compaction, shield, estimate, and flightlog remain off after init --apply
status_before="$(python -m luna_app_promptsuite status --json)"
grep -q '"enabled": false' <<<"$status_before"

python -m luna_app_promptsuite on >/dev/null
status_after="$(python -m luna_app_promptsuite status --json)"
grep -q '"enabled": true' <<<"$status_after"
python -m luna_app_promptsuite doctor --strict >/dev/null

# Mission Control snapshot and JSON output
dash_json="$(python -m luna_app_promptsuite control --json --days 7)"
grep -q '"effective_reduction_pct"' <<<"$dash_json"
grep -q '"shield_events"' <<<"$dash_json"
grep -q '"estimates"' <<<"$dash_json"
grep -q '"flightlog_events"' <<<"$dash_json"
python -m luna_app_promptsuite control --snapshot "$tmp/suite-dash.html" >/dev/null
test -f "$tmp/suite-dash.html"
grep -q '<title>PromptSuite Mission Control</title>' "$tmp/suite-dash.html"
grep -q 'Shield guardrails' "$tmp/suite-dash.html"
grep -q 'Estimate accuracy' "$tmp/suite-dash.html"
grep -q 'Flightlog' "$tmp/suite-dash.html"

python -m luna_app_promptsuite off >/dev/null
python -m luna_app_promptsuite uninstall --purge --yes >/dev/null

test ! -e "$XDG_DATA_HOME/luna_app_promptsuite"
test ! -e "$XDG_DATA_HOME/luna-app-promptsuite-telemetry"
test ! -e "$XDG_DATA_HOME/luna-app-promptsuite-compact"
test ! -e "$XDG_DATA_HOME/luna-app-promptsuite-library"
test ! -e "$XDG_DATA_HOME/luna-app-promptsuite-shield"
test ! -e "$XDG_DATA_HOME/luna-app-promptsuite-estimate"
test ! -e "$XDG_DATA_HOME/luna-app-promptsuite-flightlog"
test ! -e "$HOME/.claude/skills/pl-code-review/SKILL.md"
echo "e2e OK"
