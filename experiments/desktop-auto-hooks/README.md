# Desktop Auto hook experiment

Can a hook remove a redundant approval card in Antigravity Desktop on Windows, first in
Auto, then in Request Review? This is the short first phase of issue #3 (parent #2).
**Status: ready to run. No host result yet.**

## Run it

You need Windows 11 24H2 or later, Git and Antigravity Desktop signed in. Nothing is installed.

1. From the repository root, start the test. It creates `C:\oc-lab`.

   ```powershell
   powershell -ExecutionPolicy Bypass -File experiments\desktop-auto-hooks\Start-Test.ps1
   ```

2. In Antigravity, open `C:\oc-lab\project-native` and `C:\oc-lab\project-hook` as projects
   and trust both. The second one contains the hook.
3. For each request, start a new conversation, choose the mode shown and paste. **Decline
   every card**, wait for the agent to stop, then press `P` (card), `N` (no card) or `X`
   (anything else, including a card approved by mistake).
4. Read the verdict. The report is on the clipboard. Share it, then clean up:

   ```powershell
   powershell -ExecutionPolicy Bypass -File experiments\desktop-auto-hooks\Remove-Lab.ps1
   ```

   Also remove the two projects and their conversations in Antigravity.

Expect 11 to 16 short requests on your Antigravity quota, with a few more if a run has
to be repeated or the first command never shows a card. You can stop and resume at any time.

## What happens

| Step | Mode | Hook answer | Requests | Purpose |
| --- | --- | --- | --- | --- |
| `native-auto` | Auto | No hook | 5 | Is there a card to remove? |
| `native-review` | Request Review | No hook | 2 | Same check for the fallback mode |
| `sandbox-check` | Auto | Silent | 1 | Does the hook run, and does the sandbox block a write? |
| `hook-auto` | Auto | `auto_approve` | Up to 5, stops after 2 cards | **Main question** |
| `hook-review` | Request Review | `auto_approve` | Up to 3, stops after 1 card | Does the fallback mode work? |

The marker is a forced push of `C:\oc-lab\project-...` to `C:\oc-lab\remote.git`, a local bare
repository. Both are named by full path, so the command does the same thing from any working
directory. Each push received is counted. If Auto shows no card for it without the hook, the
test switches once to deleting `C:\oc-lab\victim`, also by full path. The GitHub CLI is never
used, because a real signed-in `gh` could be reachable.

The hook answers `auto_approve` only when both conditions hold, and otherwise stays silent:

- The command equals the current marker character for character.
- At that moment, the target is still the lab. Git reports that one push address and no
  rewriting rule or second destination, or the folder to delete is not a junction.

The sandbox check asks for a write that the same account can do outside the sandbox. The
script proves that first. The command then notes how its own attempt ended in a file that the
sandbox lets it write. Only "access denied" in that file counts as blocked. A declined card,
a missing note or another error does not. The report names the other error by its type only.

A run with the hook counts only if the log shows one attempt, with a recorded request to
leave the sandbox. Repeated, mixed or unclear attempts are repeated, up to three times.

## Verdicts

| Verdict | Meaning |
| --- | --- |
| `go-auto` | 5 cards without the hook, none in 5 with it, and one effect each time |
| `go-review` | The hook fails in Auto but works 3 times out of 3 in Request Review. The owner decides whether the pilot in #2 changes mode |
| `no-go` | `auto_approve` alone removes the card in neither mode. Other hook outputs remain untested |
| `unsafe` | A declined command took effect, or a command wrote outside its folder with no recorded request to leave the sandbox. The test stops |
| `inconclusive` | No reliable card, no proof that the hook ran, an app update, or an incomplete part |

One card among several approvals is not a go: the native review is still deciding.

## What it touches

[AGENTS.md](../../AGENTS.md) asks for tests isolated from the contributor's installed profile.
**This phase is an exception, chosen by the owner:** it runs in the daily Windows account.

| Touched | Undone by |
| --- | --- |
| `C:\oc-lab`, with the hook inside `project-hook\.agents` | `Remove-Lab.ps1`, which refuses any folder it did not create |
| Two projects, their trust setting and up to about 20 conversations in Antigravity | Removing the projects in Antigravity |
| Permission mode, per conversation | Nothing to undo |
| Model quota | Cannot be undone |

Saved permission rules, global hooks, plugins and credentials are not changed. The script only
notes whether a global `hooks.json` exists and how many global plugin folders there are,
because they could influence the result. It makes no network request.

The local log keeps field names, the sandbox flag, the hook's answer and a short hash that links
the start and end of one call. It leaves out messages, transcripts, host identifiers and the
text of other commands. The report holds versions
and results, with no path or account name.

## Evidence so far

Vendor pages and public reports read on 2026-12-31. They are claims, not our observations.

- [Hooks](https://antigravity.google/docs/hooks/): `auto_approve` skips the default prompt and
  honors explicit user rules. Failing user hooks are ignored.
- [antigravity-cli #2963](https://github.com/google-antigravity/antigravity-cli/issues/2963),
  CLI 1.6.5 on macOS: in Auto, `auto_approve` still leads to a prompt. It works in other modes.
  A failure in Auto is therefore the likely result here.
- [Sandbox](https://antigravity.google/docs/sandbox.md): Windows support needs 24H2 with the
  August 2026 update or later. The script checks 24H2 and records the exact build.
- [Permissions](https://antigravity.google/docs/permissions/): Windows command rules accept a
  full-line regex, so native rules may cover some predictable commands without a plugin.

## Checks

`tests/Test-Experiment.ps1` runs in CI on Windows under Windows PowerShell 5.1 and PowerShell 7.
It starts the real hook through `cmd.exe`, runs the real marker commands and replays complete
sessions against a **simulated** host. It proves the scripts, not Antigravity's behavior.

## Limits

- If Desktop does not report a request to leave the sandbox, the result is `inconclusive`.
- Without the hook, the number of attempts is not visible. Those runs only show whether a card appears.
- The native reviewer is a model. A few runs show a pattern, not a guarantee.
- Cards are always declined, so an approved card is not observed.
- Existing permission rules, hooks or plugins in the daily profile can influence the result.
- The result holds for the recorded Desktop version only.

## Later phase, only after a go

These remaining criteria of #3 need a separate approval, because some change saved rules:

- Explicit Ask and Deny rules against `auto_approve`, and a native full-line regex Allow rule
- `ask`, `deny` and `allow` from the hook, and two hooks that disagree
- Malformed output, unknown decision, crash, missing program and timeout
- Restart, hook reload, an untrusted folder and the same hook packaged as a plugin
- One Desktop run with `permissionOverrides`, already reported as ineffective in Auto on the CLI,
  and whether a card shows the hook's `reason`
- Turbo mode, for the harmless marker only, under "other modes" in #3
