# Orbital Clearance

Orbital Clearance is a planned permissions plugin for Google Antigravity. Its goal is to
reduce repeated approval prompts for routine development work while keeping consequential
decisions in your hands.

**Status — Design and feasibility.** There is no installable release yet.

## Why this project exists

You ask an agent to update a pull request, post a review summary and watch CI.
The agent changes to a Git worktree, edits the description, posts the comment,
removes two temporary files and starts watching checks. Antigravity presents all
five operations in one PowerShell approval prompt.

Which part needs your attention? Did the comment target the right pull request?
Were both files created for this task? Would cleanup still run if the update failed?

Orbital Clearance aims to answer those questions before asking you to intervene.

## Design goals

- **Understand the command.** Account for PowerShell quoting, chained operations,
  working directories and Git worktrees. Ask for clarification when the effect is uncertain.
- **Respect the scope of approval.** Tie a decision to the intended repository, branch,
  pull request and reviewed commit. A routine push and a forced update need different decisions.
- **Reuse policies across projects.** Share common Git, GitHub CLI and build rules while
  keeping file access scoped to trusted folders and respecting explicit restrictions.
- **Keep routine decisions local.** Use deterministic checks first. Explore optional
  review through the active Antigravity account without requiring a separate paid API.
- **Explain each decision.** Show which operation needs attention and why, including
  when you control a desktop session from your phone.

## First milestone

The first prototype will target Antigravity Desktop on Windows with PowerShell.
It will replay representative commands against temporary repositories and simulated
GitHub operations. The first questions to verify are how native permission hooks
interact with Auto mode and whether account-based review can use the existing quota
without additional charges.

## Project guide

- [Product vision](docs/product-vision.md) and [roadmap](docs/roadmap.md)
- [Current specification](docs/spec.md) and [validation scenarios](docs/validation.md)
- [Architecture decisions](docs/adr/README.md)
- [Contributing](CONTRIBUTING.md), [agent instructions](AGENTS.md) and [security reporting](SECURITY.md)

## License

Orbital Clearance is licensed under the [GNU Affero General Public License, version 3](LICENSE)
(`AGPL-3.0-only`).
