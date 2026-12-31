# Architecture decision records

There are no accepted architecture decisions yet. The [specification](../spec.md)
lists the questions under investigation.

## Process

1. Copy the [template](template.md) to the next unused `NNNN-short-topic.md` filename.
   Open a focused documentation PR with status **Proposed**. Add an index entry and
   update the [digest](DECISIONS.md) in the same PR.
2. Ask for independent review of the decision, alternatives, evidence and consequences.
   Record the owner's decision before marking an ADR **Accepted**.
3. At acceptance, align the specification, index and digest. Add a dated note to any
   affected earlier ADR describing the exact scope of the change and surviving rules.
   Preserve its original date and rationale.
4. Use **Extends** to add compatible scope and **Supersedes** or **Partially supersedes**
   to replace a rule. Keep dependent implementation in a later PR.

## Index

Add one linked entry per proposal with its number, title, status and relationship to
earlier decisions. Keep declined and superseded records available for context.
