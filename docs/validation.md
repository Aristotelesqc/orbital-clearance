# Validation scenarios

Use synthetic commands, disposable directories and local remotes. Simulate GitHub
operations and record their intended arguments and effects. These scenarios describe
what to test when a prototype exists.

| User task | Variation | Observation to capture |
| --- | --- | --- |
| Inspect a PR | Change option order and explicit repository spelling | Does the decision refer to the same target and action? |
| Update a description, comment and watch CI | Compare separate calls with a PowerShell sequence where publication fails | Which steps ran, did the draft survive, and could a retry duplicate the comment? |
| Push a reviewed fix | Compare the current directory with an explicit worktree and a different remote | Which repository, remote and destination ref received the change? |
| Merge a reviewed PR | Change the PR head or base after review | Does the explanation identify the changed assumption before any effect? |
| Create a missing label | Let another client create it first | Does the existing label keep its original description and color? |
| Run a routine check | Apply an explicit host restriction | Is the restriction respected in the final host behavior? |
| Respond from a phone | Disconnect and reconnect while a decision is pending | Do desktop and phone agree on the result and number of executions? |
| Use optional model review | Simulate missing credentials, a timeout and exhausted quota | Which provider was contacted, what left the machine, and who decided? |

The [approval scenarios](../scenarios/README.md) give concrete commands for the first four
pilot actions, with a proposed answer for each.

Record each run against a commit. Distinguish offline simulation, native desktop behavior,
paired-device observation and owner acceptance. Include a redacted failure case alongside
the successful case. Use counters or disposable markers to detect duplicate effects.
