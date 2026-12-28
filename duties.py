"""Duty tasks for the project."""

from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path
from typing import TYPE_CHECKING

from duty import duty

if TYPE_CHECKING:
    from duty.context import Context

SHELL_TEMPLATE_SUFFIXES = (".sh.tmpl", ".bash.tmpl")
SHELL_SHEBANG = re.compile(r"^#!.*\b(sh|bash)\b", re.MULTILINE)
# .shellcheckrc hides parse errors because of template syntax, which rendering removes, so this
# list stands in for it. The shared helpers trigger the last three: SC2119 and SC2120 (optional
# arguments never passed) and SC2329 (function never called).
SHELLCHECK_EXCLUSIONS = "SC1091,SC2001,SC2034,SC2236,SC2317,SC2119,SC2120,SC2329"
CI = os.environ.get("CI", "0") in {"1", "true", "yes"}


def pyprefix(title: str) -> str:
    """Add a prefix to the title if CI is true.

    Args:
        title (str): The task title to display.

    Returns:
        str: Title with prefix if CI is true.
    """
    if CI:
        prefix = f"(python{sys.version_info.major}.{sys.version_info.minor})"
        return f"{prefix:14}{title}"
    return title


@duty(silent=True)
def clean(ctx: Context) -> None:
    """Clean the project."""
    ctx.run("find . -name '.DS_Store' -delete")


@duty
def typos(ctx: Context) -> None:
    """Check the code with typos."""
    ctx.run(
        ["typos", "--config", ".typos.toml"],
        title=pyprefix("typos check"),
        command="typos --config .typos.toml",
    )


@duty
def ruff(ctx: Context) -> None:
    """Check Python linting and formatting with ruff."""
    ctx.run(["ruff", "check", "--no-fix"], title=pyprefix("ruff check"))
    ctx.run(["ruff", "format", "--check"], title=pyprefix("ruff format"))


@duty
def ty(ctx: Context) -> None:
    """Check Python types with ty."""
    ctx.run(["ty", "check"], title=pyprefix("ty check"))


def find_shell_templates() -> list[Path]:
    """Find the bash and sh templates that shellcheck cannot read until they are rendered.

    Returns:
        list[Path]: Tracked template files that produce shell code.
    """
    tracked = subprocess.run(
        ["git", "ls-files", "-z", "*.tmpl"], check=True, capture_output=True, text=True
    ).stdout
    templates = [Path(name) for name in tracked.split("\0") if name and Path(name).is_file()]
    return [
        template
        for template in templates
        if template.name.endswith(SHELL_TEMPLATE_SUFFIXES)
        or SHELL_SHEBANG.search(template.read_text(encoding="utf-8"))
    ]


def check_shell_templates() -> bool:
    """Render each shell template for this machine and run shellcheck on the result.

    Returns:
        bool: True if every template renders and passes shellcheck.
    """
    failed = False
    empty: list[str] = []
    templates = find_shell_templates()
    for template in templates:
        source = template.read_text(encoding="utf-8")
        render_command = ["chezmoi", "execute-template", "--source", str(Path.cwd())]
        # Without secrets, a template never prompts for 1Password or prints a secret here
        if "onepasswordRead" in source:
            render_command += ["--override-data", '{"use_secrets": false}']
        rendered = subprocess.run(
            render_command, check=False, input=source, capture_output=True, text=True
        )
        if rendered.returncode != 0:
            failed = True
            print(f"{template}: chezmoi could not render the template\n{rendered.stderr}")
            continue
        if not rendered.stdout.strip():
            empty.append(str(template))
            continue
        result = subprocess.run(
            ["shellcheck", "--norc", "--shell=bash", f"--exclude={SHELLCHECK_EXCLUSIONS}", "-"],
            check=False,
            input=rendered.stdout,
            capture_output=True,
            text=True,
        )
        if result.returncode != 0:
            failed = True
            print(f"{template} (line numbers are from the rendered file)")
            print(result.stdout + result.stderr)

    print(f"Checked {len(templates) - len(empty)} of {len(templates)} shell templates")
    if empty:
        print("Not checked, because they render to nothing on this machine:")
        print("\n".join(f"  {name}" for name in empty))
    return not failed


@duty(capture=False)
def shell_templates(ctx: Context) -> None:
    """Render the shell templates and check them with shellcheck."""
    ctx.run(check_shell_templates, title="shellcheck templates")


@duty(skip_if=CI, skip_reason="skip prek in CI environments")
def precommit(ctx: Context) -> None:
    """Run prek hooks."""
    ctx.run(
        "SKIP=typos,ruff-check,ruff-format,ty prek run --all-files",
        title=pyprefix("prek hooks"),
    )


@duty(pre=[typos, ruff, ty, precommit], capture=CI)
def lint(ctx: Context) -> None:
    """Run all linting duties."""


@duty(capture=CI)
def update(ctx: Context) -> None:
    """Update the project."""
    ctx.run(["uv", "lock", "--upgrade"], title="update uv lock")
    ctx.run(["uv", "sync"], title="update uv sync")
    ctx.run(["prek", "autoupdate"], title="prek autoupdate")
