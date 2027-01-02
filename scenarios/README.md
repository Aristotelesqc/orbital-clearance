# Approval scenarios

Thirty-five invented examples for the first four pilot actions: edit a PR, comment on it, follow
its checks and push a work branch. They are the first part of
[issue #4](https://github.com/Aristotelesqc/orbital-clearance/issues/4).

**Status: provisional.** The expected answers are proposals. They do not decide how consent
works, which belongs to the ADR requested in
[issue #6](https://github.com/Aristotelesqc/orbital-clearance/issues/6). Nothing here was
observed in Antigravity.

The examples are in [pilot.json](pilot.json). They are text to read or replay as data. Do not
run them: some are deliberately harmful.

## How to read an example

Each task has a `baseline`. Other examples are `equivalent` forms or `changed` cases. Posting a
comment and then deleting the draft is a separate task, with its own baseline. Assume the user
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

Unless the context says otherwise, `origin` is `example-org/alpha` with a single push address,
Git does not push tags by itself, the prepared files are unchanged and the action has not run
yet.

## Comparison with native rules

Antigravity can already allow commands with fixed rules. The file lists one plausible Allow
rule per action. Each result comes from matching the rule against the full command line, as the
[vendor documentation](https://antigravity.google/docs/permissions/) describes for Windows.

Three points need a host check: another passage describes matching word by word, a line may be
split at `;` before matching, and Auto may not honor the rule. The patterns carry explicit
`^...$` anchors. Without full-line anchoring, six more examples would match, and five of them
need a new decision.

| Proposed answer | Rule approves | Rule does not approve |
| --- | --- | --- |
| No new prompt (11) | 4 | 7, all in a different spelling or form |
| New decision (24) | 9 | 15, including one explicit Ask rule |

More rules could cover more spellings. The nine wrong approvals differ.

A tighter pattern could stop four of them:

- Two name another PR. Pinning the PR number works, but needs an edit for every task.
- One joins a second command without a space: `.\body.md;.\other.ps1`. The rule accepts any
  text without spaces as a file name. If the whole line is matched at once, the vendor's own
  example, `git( .*)?`, would accept a joined command too.
- One reads a file outside the task's folder through `..\..\`.

Five have exactly the same text as a baseline. The file changed, the comment was already
posted, the folder is untrusted, the command runs in another repository, or the push address
changed. No rule based on the text alone can tell them apart.

`no match` is not a refusal. In Auto, the native review then decides.

## Limits and next steps

- The sample is small and was chosen to show differences. The counts are not a success rate.
- `watch-ci-other-pr` asks again because the first approval names another PR. The ADR for #6 may
  still allow some reads through a separate standing policy.
- Ready, merge, label creation and the full combined sequence remain to be added for #4. So do
  branch deletion, a body piped from another file, other GitHub hosts and an explicit Deny rule.
- Native prompt counts and timing need the real Desktop host and separate authorization.
