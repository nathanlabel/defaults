"""Launch the nearest project from a WezTerm pane (Python 3.11+)."""

import argparse
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tomllib


class LaunchError(Exception):
    pass


def python_command(root, project):
    scripts = project.get("project", {}).get("scripts", {})
    if len(scripts) == 1:
        return ["uv", "run", next(iter(scripts))]
    if len(scripts) > 1:
        raise LaunchError("Multiple Python entry points. Set .run-project.json to choose one.")

    prefix = ["uv", "run", "python"] if project or (root / "uv.lock").exists() else [sys.executable]
    for name in ("main.py", "app.py", "game.py"):
        if (root / name).is_file():
            return prefix + [name]
    if (root / "__main__.py").is_file():
        return prefix + ["."]
    modules = list(root.glob("*/__main__.py"))
    if len(modules) == 1:
        return prefix + ["-m", modules[0].parent.name]
    files = list(root.glob("*.py"))
    if len(files) == 1:
        return prefix + [files[0].name]
    raise LaunchError("No unique Python entry point. Set .run-project.json with the launch command.")


def detect(start):
    """Return (project directory, argument list), without executing anything."""
    start = Path(start).resolve()
    for root in (start, *start.parents):
        override = root / ".run-project.json"
        if override.is_file():
            command = json.loads(override.read_text(encoding="utf-8-sig")).get("command")
            if not isinstance(command, list) or not command or not all(isinstance(x, str) and x for x in command):
                raise LaunchError('.run-project.json needs a non-empty "command" array of strings.')
            return root, command

        package = root / "package.json"
        if package.is_file():
            data = json.loads(package.read_text(encoding="utf-8-sig"))
            scripts = data.get("scripts", {})
            task = next((name for name in ("dev", "start") if scripts.get(name)), None)
            if not task:
                raise LaunchError(f"{root}: package.json has no dev or start script. Set .run-project.json.")
            declared = data.get("packageManager", "").split("@", 1)[0]
            manager = declared if declared in ("npm", "pnpm", "yarn", "bun") else None
            if not manager:
                for filename, candidate in (("pnpm-lock.yaml", "pnpm"), ("yarn.lock", "yarn"), ("bun.lock", "bun"), ("bun.lockb", "bun"), ("package-lock.json", "npm")):
                    if (root / filename).exists():
                        manager = candidate
                        break
            return root, [manager or "npm", "run", task]

        pyproject = root / "pyproject.toml"
        if pyproject.is_file():
            project = tomllib.loads(pyproject.read_text(encoding="utf-8-sig"))
            # An empty pyproject still identifies a uv project.
            return root, python_command(root, project or {"project": {}})
        if (root / "uv.lock").is_file():
            return root, python_command(root, {})
        if (root / ".git").exists():
            break

    # Standalone scripts are a fallback; nested scripts should use their project.
    return start, python_command(start, {})


def detect_file(filename):
    """Run a Python file using its nearest project environment."""
    filename = Path(filename).resolve()
    if filename.suffix.lower() != ".py" or not filename.is_file():
        raise LaunchError(f"Not a Python file: {filename}")
    for root in (filename.parent, *filename.parent.parents):
        for relative in (".venv/Scripts/python.exe", ".venv/bin/python"):
            interpreter = root / relative
            if interpreter.is_file():
                return root, [str(interpreter), str(filename)]
        if (root / "pyproject.toml").is_file() or (root / "uv.lock").is_file():
            return root, ["uv", "run", "python", str(filename)]
        if (root / ".git").exists():
            return root, [sys.executable, str(filename)]
    return filename.parent, [sys.executable, str(filename)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cwd", type=Path, default=Path.cwd())
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--interactive", action="store_true")
    parser.add_argument("--file", type=Path, help="Run this Python file instead of the project entry point")
    args = parser.parse_args()
    result = 1
    try:
        root, command = detect_file(args.file) if args.file else detect(args.cwd)
        print(f"Project: {root}", flush=True)
        print(f"Running: {subprocess.list2cmdline(command)}", flush=True)
        if args.dry_run:
            return 0
        executable = shutil.which(command[0])
        if not executable:
            raise LaunchError(f"Command not found: {command[0]}. Install it or add it to PATH.")
        os.chdir(root)
        result = subprocess.call([executable, *command[1:]])
        print(f"\nExited with code {result}", flush=True)
    except KeyboardInterrupt:
        print("\nStopped.")
        result = 130
    except (LaunchError, OSError, ValueError) as error:
        print(f"Cannot launch project: {error}", file=sys.stderr)
    if args.interactive:
        try:
            input("\nPress Enter to close this pane...")
        except (EOFError, KeyboardInterrupt):
            pass
    return result


if __name__ == "__main__":
    sys.exit(main())
