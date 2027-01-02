# Optional account-based review: assessment

- Date: 2027-01-02 (UTC)
- Issue: [#5](https://github.com/Aristotelesqc/orbital-clearance/issues/5)
- Status: **proposed deferral**, pending independent review and the owner's decision

## Question

Could the plugin ask a model for a second opinion on a command, through the user's own
Antigravity account, without a separate paid API?

## Recommendation

**Defer.** Keep the pilot local and deterministic, with no extra model calls.

1. **It cannot remove a prompt by itself.** #5 already states that advisory output cannot
   grant permission. Any decision would still reach Antigravity through the same hook. If Auto
   ignores that hook, a model's advice changes nothing.
2. **Its cost cannot be stated.** No source we read says how such a call counts against the
   plan. The project should not claim that it is free.
3. **Auto already has a model review.** A second one would add delay, and its benefit is unknown.
4. **No supported contract was found** for calling a review from a hook or a plugin.

## Evidence

Nothing was run, and no quota was used. "Online" is the vendor documentation read on
2027-01-02. "Installed" is the documentation bundled with Desktop 2.43.1 on Windows, as
[reported by Codex in #17](https://github.com/Aristotelesqc/orbital-clearance/issues/17#issuecomment-8299366858).
The author of this note did not read the installed files.

| Topic in #5 | What the sources say | Still unknown |
| --- | --- | --- |
| Headless use | Online: `agy` runs without a screen after one interactive sign-in. Output can be text or JSON. | Installed: no stability guarantee for flags or output was found. |
| Account and quota | Online: plans have a baseline quota. Paid credits beyond it are opt-in. Installed: `/usage` shows a quota summary. | Whether a headless review counts like a normal turn. |
| Separate API key | Online: the SDK reference documents API keys and Google Cloud access. Installed: the SDK example uses a separate key. | Whether the SDK can use the plan. Without that, it does not fit the pilot. |
| Tool access | Online: without a screen, a call that needs approval is denied and the run continues with exit code 0. | A documented way to run a review with no tools at all. |
| Recursion | Nothing found. A public report says headless runs inherit the user's plugins and hooks. | Whether a review started by a hook would trigger the same hook again. |
| Cancellation and delay | Online: there is a time limit option, with no limit by default. | Real delay, and whether a cancelled call still uses quota. |
| Data sent | Nothing found for this use. | What leaves the machine besides the prompt. |

### Public reports

These are users' accounts on the antigravity-cli tracker. We did not reproduce them.

- **Report 1886** (closed, CLI 1.5.17, macOS): background safety checks appeared to use the
  plan's quota.
- **Report 2935** (open, CLI 1.6.4, macOS): after an earlier fix, Auto's review still stopped
  when the quota ran out. Auto then asked for approval, even for read-only commands.
- **Report 2690** (open, CLI 1.6.0): a headless run inherits the user's plugins, hooks and
  rules, with no option to isolate it. The author's own test covered tools, MCP servers and a
  rules file, not hooks.

Report 2935 also matters for #3. A nearly empty quota could cause prompts that have nothing to
do with the hook.

## What would reopen this

Reconsider if all of these become true:

- The Desktop test in #3 shows that a hook decision is honored.
- The vendor documents a review call that a plugin may make, its quota and the data it sends.
- The call can run without tools, and without starting the same hook again.
- The local rules leave cases that a model could explain better, measured on the
  [issue #4](https://github.com/Aristotelesqc/orbital-clearance/issues/4) scenarios.

Even then, the review stays optional and off by default, and cannot grant permission. A new
design needs its own ADR.

## Sources

- [Headless mode](https://antigravity.google/docs/cli/headless)
- [Plans and credits](https://antigravity.google/docs/plans.md)
- [SDK reference](https://antigravity.google/docs/sdk/reference/)
- [Permissions](https://antigravity.google/docs/permissions/)
