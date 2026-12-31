# Roadmap

This sequence is provisional. Track work and acceptance in
[GitHub issues](https://github.com/Aristotelesqc/orbital-clearance/issues).

## 1. Establish host behavior

Observe how Antigravity Desktop handles an isolated harmless request on Windows.
Compare the default decision, explicit restrictions, a hook response, a timeout and
an unavailable hook. Record the host and PowerShell versions and whether the action
ran exactly once. Check Remote Control against the same desktop session.

## 2. Replay representative tasks

Build a reproducible offline set of [scenarios](validation.md). Include equivalent
command forms, changing repository context, partial completion and retries. Measure
both unnecessary prompts and actions that exceeded the intended scope.

## 3. Decide on integration

Review the findings with the owner. Propose the supported host contract and decision
boundaries through [ADRs](adr/README.md). Evaluate the cost and privacy of optional
account-based review separately.

## 4. Evaluate a pilot

Once the relevant decisions are accepted, test installation, explanation of decisions,
disabling and removal in an isolated profile. Gather evidence before proposing a release.
