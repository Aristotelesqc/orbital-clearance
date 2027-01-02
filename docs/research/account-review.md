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
The author of this note did not read the installed files. Online pages were read through a page
summarizer, which can miss details.

| Topic in #5 | What the sources say | Still unknown |
| --- | --- | --- |
| Headless use | Online: `agy` runs without a screen after one interactive sign-in. Output can be text or JSON. | Installed: no stability guarantee for flags or output was found. |
| Account and quota | Online: personal and Team plans include a baseline quota. Workspace and Google Cloud pay-as-you-go do not, so usage is paid from the first call. Opt-in credits beyond the baseline exist for paid Pro and Ultra. Installed: `/usage` shows a quota summary. | Whether a headless review counts like a normal turn. |
| Model and provider | Online: a headless run with a pinned model fails instead of silently using another one. Installed: workflows expose token counts and budgets. | Which model an unpinned review would use, and what happens when its quota runs out. |
| Separate API key | Online: the SDK reference documents API keys and Google Cloud access. Installed: the SDK example uses a separate key. | Whether the SDK can use the plan. Without that, it does not fit the pilot. |
| Tool access | Online: without a screen, a call that needs approval is denied and the run continues with exit code 0. Tools that are already allowed can still run. Installed: an error raised by a hook gives a nonzero exit code. | A documented guarantee that a review runs with no tools at all. |
| Recursion | No safeguard found. In report 2690, a vendor collaborator confirms that a headless run has no option to turn off plugins, hooks or rules. | Whether a review started by a hook would trigger the same hook again. |
| Cancellation and delay | Online: there is a time limit option, with no limit by default. | Real delay, and whether a cancelled call still uses quota. |
| Data sent | Nothing found for this use. | What leaves the machine besides the prompt. |

### Public reports

These come from the antigravity-cli tracker. We did not reproduce them.

- **[Report 1886](https://github.com/google-antigravity/antigravity-cli/issues/1886)** (CLI
  1.5.17, macOS, closed as completed on 2026-12-20): background safety checks appeared to use the
  plan's quota. According to the independent review of this note, a collaborator wrote that these
  checks no longer do. We could not read that comment.
- **[Report 2935](https://github.com/google-antigravity/antigravity-cli/issues/2935)** (open, CLI
  1.6.4 through `agy acp`, macOS): after that fix, Auto's own review still stopped when the quota
  ran out. Auto then asked for approval, even for read-only commands.
- **[Report 2690](https://github.com/google-antigravity/antigravity-cli/issues/2690)** (open, CLI
  1.6.0): asks for a way to isolate headless runs. A collaborator confirmed that the options do
  not exist, and suggested a custom agent with an explicit tool list as a partial workaround.

Report 2935 may also matter for #3. If Desktop behaves the same way, which is unverified, an
empty quota could cause prompts that have nothing to do with the hook.

## What would reopen this

Reconsider if all of these become true:

- The Desktop test in #3 shows that a hook can remove a prompt, or at least show its reason to
  the user.
- The vendor documents a review call that a plugin may make, its quota and the data it sends.
- The call can run without tools, and without starting the same hook again.
- The local rules leave cases that a model could explain better, measured on the
  [issue #4](https://github.com/Aristotelesqc/orbital-clearance/issues/4) scenarios.

Even then, the review stays optional and off by default, and cannot grant permission. A new
design needs its own ADR.

## Sources

Vendor pages, read on 2027-01-02:

- [Headless mode](https://antigravity.google/docs/cli/headless)
- [Plans and credits](https://antigravity.google/docs/plans.md)
- [SDK reference](https://antigravity.google/docs/sdk/reference/)
- [Permissions](https://antigravity.google/docs/permissions/)
