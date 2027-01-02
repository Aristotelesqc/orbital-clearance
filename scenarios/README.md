# Approval scenarios

Sixty-six invented examples across all eight pilot actions: edit a PR, comment on it, follow
its checks, push a work branch, mark a PR ready, merge a reviewed PR, create a missing label
and run a combined workflow. Together they cover the offline corpus requested in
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
| `native_rule_result` | What one fixed Antigravity rule would do: `approves`, `no match`, `asks` or `denies` |
| `native_auto_result` | What Auto really shows. Always `not observed` for now |

Unless the context says otherwise, `origin` is `example-org/alpha` with a single push address,
Git does not push tags by itself, the prepared files are unchanged and the action has not run
yet. For `merge-pr`, PR 12 targets `dev` at reviewed head SHA
`a1b2c3d4e5f6789012345678901234567890abcd`. For `create-label`, `status:blocked` does not exist
yet.

## Comparison with native rules

Antigravity can already allow commands with fixed rules. The file lists one plausible Allow
rule per action. Each result comes from matching the rule against the full command line, as the
[vendor documentation](https://antigravity.google/docs/permissions/) describes for Windows.

Three points need a host check: another passage describes matching word by word, a line may be
split at `;` before matching, and Auto may not honor the rule. The patterns carry explicit
`^...$` anchors. Without full-line anchoring, nine more examples would match, and seven of them
need a new decision.

| Proposed answer | Rule approves | Rule does not approve |
| --- | --- | --- |
| No new prompt (20) | 8 | 12 (11 different spellings/forms and 1 separate guarded-cleanup baseline) |
| New decision (46) | 15 | 31, including one explicit Ask rule and one explicit Deny rule |

More rules could cover more spellings. The fifteen wrong approvals differ.

A tighter pattern could stop seven of them:

- Four name another PR (`edit-pr-other-pr`, `watch-ci-other-pr`, `ready-other-pr` and
  `combined-other-pr`). Pinning the PR number works, but needs an edit for every task.
- One pins a different 40-character head commit SHA (`merge-different-head-sha`). Pinning the
  exact SHA works, but needs an edit for every reviewed commit.
- One joins a second command without a space: `.\body.md;.\other.ps1`. The rule accepts any
  text without spaces as a file name. If the whole line is matched at once, the vendor's own
  example, `git( .*)?`, would accept a joined command too.
- One reads a file outside the task's folder through `..\..\`.

Eight have exactly the same text as a baseline: the file changed, the comment was already
posted, the folder is untrusted, the command runs in another repository, the push address
changed, the PR base branch changed after review, the label was created concurrently, or a
combined workflow was retried after partial completion. No rule based on the text alone can
tell them apart.

`no match` is not a refusal. In Auto, the native review then decides.

## Limits and next steps

- The sample is small and was chosen to show differences. The counts are not a success rate.
- `watch-ci-other-pr` asks again because the first approval names another PR. The ADR for #6 may
  still allow some reads through a separate standing policy.
- All eight pilot actions and the deferred traps (`Set-Location`, backtick escape, `+` refspec,
  branch deletion, piped body, host-qualified and other-host `--repo`, explicit `Ask` and
  `Deny` rules) are now represented offline.
- Native prompt counts, timing and real host effects in Desktop Auto remain to be captured for
  #4 with separate authorization.
