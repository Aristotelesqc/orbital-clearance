# Contributing to Orbital Clearance

Start with the [roadmap](docs/roadmap.md) and [open issues](https://github.com/Aristotelesqc/orbital-clearance/issues).
A useful report describes the intended task, the exact synthetic command, the permission
prompt or outcome and the behavior you expected. Route sensitive reports through
[SECURITY.md](SECURITY.md).

## Workflow

Read [AGENTS.md](AGENTS.md) for the engineering rules. Start from `dev`, work on a
focused branch and open a pull request into `dev`. See the
[branch and review guide](docs/agents/pr-workflow.md) for the full process.

## Checks

From the repository root, with Python 3.10 or newer and Git available, run:

```sh
python scripts/check-docs.py
git diff --check
git diff --cached --check
```

The documentation check uses the Python standard library. It checks the tracked Markdown
files for broken relative file links and required repository documents. The Git checks
cover unstaged and staged whitespace respectively. For a committed branch, also run
`git diff --check origin/dev...HEAD` after fetching the base.

Until the first prototype lands, use the [scenario guide](docs/validation.md) to describe
reproduction steps and expected results. Include the host version and test boundary.
