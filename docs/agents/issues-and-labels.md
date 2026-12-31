# Issues and labels

Use GitHub issues as the backlog. Describe the user task, expected behavior, boundaries,
dependencies and observable acceptance criteria. Link applicable decisions and distinguish
simulated evidence from host verification.

Use the following status vocabulary when triaging work. Apply labels manually when
available. Reuse matching labels and ask before changing existing definitions.

| Status | Meaning |
| --- | --- |
| `status:backlog` | Captured for consideration |
| `status:ready` | Scope, dependencies and verification are clear |
| `status:in-progress` | A contributor is working on the issue |
| `status:review` | A PR is ready for independent review |
| `status:blocked` | A named dependency or decision is pending |
| `status:verified` | Acceptance evidence is posted for closure |

Use a single current status on open issues. Record the reason for a block and the
condition that will clear it. For larger workstreams, link each deliverable to its
parent. Check the parent task end to end before closing it. Keep partially delivered
issues open and record the outstanding criteria.
