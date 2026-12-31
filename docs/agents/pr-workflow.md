# Branches and review

Keep the primary checkout on `dev` or `main`. Fetch before starting and fast-forward
only a clean checkout. Use a dedicated worktree under the sibling directory
`../orbital-clearance-worktrees/` for each independent change.

## Integration

- Use `feat/`, `fix/`, `docs/`, `adr/`, `chore/`, `test/` or `ci/` and a short topic.
  Push commits to the topic branch. Open focused PRs into `dev`.
- Use the [PR template](../../.github/pull_request_template.md). Link an issue with
  `Refs #N` or use `Closes #N` when all acceptance criteria are met. Explain a change
  without a tracking issue in one line beginning with `No issue:`.
- An independent reviewer examines the proposed revision and posts findings on the PR
  with the commit SHA. Separate blockers from deferred validation. For later revisions,
  check the corrections, regressions and remaining findings.
- A coordinator records the integration decision after considering review, checks,
  dependencies and user-visible behavior. Merge with a merge commit. Retarget stacked
  PRs before deleting their base branch.
- Reserve `main` for owner-approved promotion PRs from `dev` or explicit hotfixes.
  Bring hotfixes back to `dev`. Obtain separate approval for tags and releases.

## Cleanup

After merge or closure, check for dependent PRs, unpublished commits and local changes.
Remove only the completed topic's worktree and branches when safe. Preserve untracked
work. Synchronize the primary checkout with a fast-forward and report anything pending.
