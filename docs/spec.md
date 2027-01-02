# Current specification

## Implementation status

Orbital Clearance is at the feasibility stage. This repository contains the project
definition and contribution tooling. Runtime language, packaging, supported host versions,
permission hooks and model integrations are open decisions.

## Questions for the first prototype

| Question | Evidence needed |
| --- | --- |
| What does the host do with each hook decision? | Compare the returned decision with the visible prompt and observed effect under Auto, including an explicit user restriction. |
| Which context is available to the hook? | Record the presence and origin of workspace, shell, command and task context using synthetic data. |
| Can the same policy work across worktrees? | Compare inferred and explicit working directories with the same branch name in two disposable repositories. |
| What reaches a paired device? | Observe the pending action, user choice and resulting desktop state through Remote Control. |
| Can optional review use the account without extra billing? | Establish supported integration, provider selection, data sent, accounting and behavior at quota exhaustion before making a cost claim. |

The [account-based review assessment](research/account-review.md) proposes to defer the last
question. It is not an accepted decision.

## Evidence conventions

Record the exact revision, environment, expected effect, actual result and limitations.
Use **proposed**, **accepted**, **implemented** and **verified** independently. Link verified
claims to the relevant test or redacted observation. Document unsupported combinations.

See the [scenario guide](validation.md) and [decision index](adr/README.md).
