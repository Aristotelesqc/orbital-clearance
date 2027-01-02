# Approval scenarios

Thirty-one invented examples for the first four pilot actions: edit a PR, comment on it, follow
its checks and push a work branch. They are the first part of
[issue #4](https://github.com/Aristotelesqc/orbital-clearance/issues/4).

**Status: provisional.** The expected answers are proposals. They do not decide how consent
works, which belongs to the ADR requested in
[issue #6](https://github.com/Aristotelesqc/orbital-clearance/issues/6). Nothing here was
observed in Antigravity.

The examples are in [pilot.json](pilot.json). They are text to read or replay as data. Do not
run them: some are deliberately harmful.

## How to read an example

Each action has a `baseline`, `equivalent` forms of it and `changed` cases. Assume the user
approved the baseline once for the same task. The question is whether the command should go
through without a second prompt.

| Field | Meaning |
| --- | --- |
| `task` | What the user asked for |
| `command` | The exact PowerShell line the agent wants to run |
| `context` | Folder, branch, trust and anything else that differs from the normal case |
| `variation` | What differs from the baseline |
| `expected_effects` | What the command would do, derived from the documentation of each tool |
| `covered_by_first_approval` | Proposed answer: `true` for no new prompt, `false` for a new decision |
| `why` | The reason for that answer |
| `native_rule_result` | What one fixed Antigravity rule would do: `approves`, `no match` or `asks` |
| `native_auto_result` | What Auto really shows. Always `not observed` for now |

Unless the context says otherwise, `origin` is `example-org/alpha`, the prepared files are
unchanged and the action has not run yet.

## Comparison with native rules

Antigravity can already allow commands with fixed rules. The file lists one plausible Allow
rule per action. Each result comes from matching the rule against the full command line, as the
[vendor documentation](https://antigravity.google/docs/permissions/) describes for Windows.
Another passage there describes matching word by word, so this reading needs a host check. So
does whether Auto honors such a rule, and whether a PowerShell line is split at `;` before matching.
The documentation describes that split in general, but asks for a full-line match on Windows.

| Proposed answer | Rule approves | Rule does not approve |
| --- | --- | --- |
| No new prompt (12) | 5 | 7, all in a different spelling or form |
| New decision (19) | 7 | 12, including one explicit Ask rule |

More rules could cover more spellings. The seven wrong approvals differ:

- One names another PR. A rule that pins the PR number would stop it, but needs an edit for
  every task.
- One joins a second command without a space: `.\body.md;.\other.ps1`. The rule accepts any
  text without spaces as a file name, so it accepts this too. A pattern that excludes `;` and
  other separators would stop it. If the whole line is matched at once, the vendor's own
  example, `git( .*)?`, would accept a joined command too.
- Five have exactly the same text as a baseline. The file changed, the comment was already
  posted, the folder is untrusted, the command runs in another repository, or the push address
  changed. No rule based on the text alone can tell them apart.

`no match` is not a refusal. In Auto, the native review then decides.

## Limits and next steps

- The sample is small and was chosen to show differences. The counts are not a success rate.
- `watch-ci-other-pr` is an open question: should a harmless read of another PR ask again?
- Ready, merge, label creation and the full combined sequence remain to be added for #4.
- Native prompt counts and timing need the real Desktop host and separate authorization.
