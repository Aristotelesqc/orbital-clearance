# Product vision

A developer has approved a fix, reviewed the resulting commit and asked an agent to
update a pull request. They should be able to follow the work from a phone without
repeatedly interpreting long PowerShell commands.

Orbital Clearance aims to make the reason for each interruption understandable. Someone
reading a prompt should be able to tell what would change, where, which part needs a
decision and what happens if they decline.

## Design priorities

- Recognize equivalent routine operations across repositories while respecting each
  workspace's file boundaries and each repository's approval rules.
- Evaluate the consequences of the whole request. A failure during publication matters
  if the next step removes the only copy of a draft.
- Prefer deterministic local evaluation. Keep separate paid services optional and make
  any data transfer or quota consumption visible before use.
- Preserve the user's ability to stop, inspect and recover. When context changes,
  explain which assumption needs to be checked again.

Windows, PowerShell and Antigravity Desktop are the first environment to investigate.
A paired phone is an important way to observe decisions made on the desktop host.

See the [current specification](spec.md) for what has been demonstrated.
