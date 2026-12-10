# defaults

Personal configuration for Neovim and WezTerm.

## Layout

- `nvim/` mirrors `%LOCALAPPDATA%\nvim`
- `wezterm/.wezterm.lua` mirrors `%USERPROFILE%\.wezterm.lua`
- `wezterm/run-project.py` mirrors `%USERPROFILE%\.config\wezterm\run-project.py`

## Sync changes

Run from PowerShell:

```powershell
& C:\repos\defaults\sync.ps1
```

The script copies the live configuration into this repository. Review the diff, then commit and push it. Codex is globally instructed to do all three whenever it changes either live configuration.

## Restore on Windows

```powershell
Copy-Item -Recurse -Force C:\repos\defaults\nvim\* "$env:LOCALAPPDATA\nvim\"
Copy-Item -Force C:\repos\defaults\wezterm\.wezterm.lua "$env:USERPROFILE\.wezterm.lua"
New-Item -ItemType Directory -Force "$env:USERPROFILE\.config\wezterm" | Out-Null
Copy-Item -Force C:\repos\defaults\wezterm\run-project.py "$env:USERPROFILE\.config\wezterm\run-project.py"
```

## Run the current project

In Neovim, press **Alt+F5** in normal or insert mode to save and run the current
Python (`.py`) file in a bottom WezTerm pane. The runner uses the nearest
`.venv`, otherwise `uv run python` for a `pyproject.toml`/`uv.lock` project,
otherwise Python on PATH. It runs from the detected project root, or the
file's directory for standalone scripts. Output and the exit code remain visible;
press Enter to close the pane after the program finishes.

Press **Alt+F1** in WezTerm to launch the nearest project in a bottom pane.
This works while Codex or Neovim is running. The directory is inherited from
the active pane; an internal Codex workspace change may not update it.
Requires Python 3.11+ on PATH, plus the project's package manager.

The runner searches the current directory and its parents, stopping at the Git
root. A `.run-project.json` override wins at each level. Node projects run the
`dev` script, falling back to `start`; packageManager or lockfiles select npm,
pnpm, Yarn or Bun. Python projects use `uv run` with a single `[project.scripts]`
entry, otherwise `main.py`, `app.py`, `game.py`, `__main__.py`, a single root
package with `__main__.py`, or a single root Python file. Multiple declared
Python entry points require an override. Standalone Python files use Python
directly. If both manifests exist in one directory, Node takes precedence.

For a custom command, create `.run-project.json` in the project root:

```json
{"command": ["uv", "run", "python", "-m", "my_app"]}
```

Arguments are passed individually; shell operators are not interpreted. Press
Ctrl+C to stop the program, then Enter to close the pane. Output stays visible
after a program exits. Each Alt+F1 press opens a new runner pane.
Preview detection without launching a program:

```powershell
python "$env:USERPROFILE\.config\wezterm\run-project.py" --dry-run --cwd C:\repos\my-project
```

## Codex status line

`codex/status-line.toml` contains the status-line settings to merge into
`%USERPROFILE%\.codex\config.toml` under `[tui]`. It shows context used, the
five-hour and weekly allowance remaining, the model, and session tokens.

Start or resume Codex after changing the file. In an already running session,
use `/statusline` to select the same fields and apply them immediately.
The full Codex config and credentials are not backed up here.
