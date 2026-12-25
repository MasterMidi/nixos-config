# EGM skills on the Mistral Vibe harness

Lessons from running `egm-brainstorm` + `egm-draft` (2026-12-23) and `egm-review` + `egm-resolve` (2026-12-24) — EGM 0.2.0, nix store install — inside Vibe.

## Persona / resource paths

- Reviewer personas and shared resources live at the **plugin root**, not inside the skill folder: `<plugin-root>/agents/*.md`, `<plugin-root>/resources/execution_instructions.md`, `<plugin-root>/docs/harnesses.md`. The skill folder itself only holds SKILL.md + references. `skills/egm-brainstorm/agents/` contains only `openai.yaml` — do not conclude personas are missing from there.
- `egm-draft` mandates reading `resources/execution_instructions.md` first; it adds design-only scope (no production code during drafting), one-question-per-turn, and explicit consensus gates.

## Subagents (Goldfish reviews)

- No named EGM agent configs are registered in Vibe, and nesting is unverified → use **direct dispatch**: spawn general-purpose children via `tools.agents.spawn` with `instructions` telling the child to read its persona file by absolute path first, then run Mode: BRAINSTORM. Spawn all lenses in parallel with `Promise.allSettled`, then `wait` for each report.
- Children do not inherit your instructions; write task-specific instructions into `instructions` and the concept into `message`.

## Gates and artifacts

- Interactive gates: exactly one question via `ask_user_question`, `multiSelect: false`, no "(Recommended)" labels, and the gate must be the **sole tool call in its response step** — finish file reads/writes in an earlier step, then output visible chat text and invoke the gate alone.
- Artifact-first: never dump drafts/briefs in chat; write `concepts_brief.md` / `design_draft.md` and link the path.
- Artifact layout: skills default to writing everything to the CWD root, which clutters the project and gives no review-round separation or brief↔design lineage. Codify a per-project layout in the project AGENTS.md (turgor, 2026-12-24: `docs/ideas/<YYYY-MM-DD>-<slug>/` for brief+draft, `docs/designs/<slug>/design.md` + `docs/designs/<slug>/round-NN/` for review rounds, repo-relative cross-refs, `Source brief:` header links, reviewed doc's jj change id pinned as `Target revision` in the consolidated header).
- Architecture decisions with >1 defensible answer must be presented as up-to-three neutral options (mechanism/trade-offs/failure conditions) and decided by the author through a gate — do not rank or pre-pick. Mechanical choices (file names, tag names, ID schemes) you decide yourself and flag.

## egm-review (verified on Vibe)

- Full uninterrupted flow (Stages 5-9) works via direct dispatch: 10 general-purpose children spawned in parallel batches with persona + standard absolute paths in `instructions`; all completed on first dispatch. Results arrive as runtime notifications after top-level `wait`.
- Artifact placement: never accept the skills' working-directory default — it clutters the project root. Define placement in the project AGENTS.md layout prose (EGM also honors an `EGM artifact directory:` line for flat single-dir setups); global rule: never root, the project's structure is the default. The design doc itself stays untouched — `egm-resolve` is a separate interactive skill, not part of the uninterrupted flow.
- Tell reviewing children explicitly to verify claims against the codebase and Gradle cache; the codebase-details and implementation-readiness lenses produce the most decisive findings (e.g. `println` cannot emit a custom logcat tag; `rememberSwipeToDismissBoxState` is `rememberSaveable`-based and can re-fire `onDismiss` after recreation).
- The intermediate zoom-out (Stage 8) is valuable as an adjudication pass: it rejects over-engineered fixes proposed by earlier reviewers (coordinators, generation IDs, timers) as YAGNI — keep its rejections binding in the consolidated report.

## egm-resolve interactive breakdown (verified on Vibe, 2026-12-24, turgor round-01)

- The breakdown loop (one finding per turn) works with the same gate rules as above; embed either/or decision points as variant options inside the single question (e.g. "Accept Option A / Accept Option B / Skip / Discuss"). Record decisions in a scratchpad checklist after every gate — a 22-item loop will outlive context compaction.
- A mid-loop user directive ("just do the most sensible for all issues") can convert all remaining items to batch-accept with the report's recommended variants — but keep ONE final diff-approval gate before applying anything to the project (standing rule: show diff + wait). Build the edited copy in /tmp, never in the project.
- Delegating the mechanical application to a child agent works well: give it an instruction file listing variant decisions + adaptations, have it source OLD strings from the target file and NEW strings from the report's Appendix A, assert every replacement matches exactly once (turgor: 80/80 ops, 0 mismatches), and report residuals instead of improvising. Review the child's residual list yourself and add consistency fixes before presenting the diff.
- Report Appendix A edit texts may contain JSON-style escaped quotes (`\"`); unescape to plain quotes when applying and verify with byte counts (backslash-quote count must be 0) — never judge by reading diffs in tool output, JSON results double-escape and make plain quotes look escaped.
- When an accepted variant contradicts other accepted edits (e.g. B5 Option B adds a third dependency), enumerate the cross-item adaptations explicitly (every passage still stating the old assumption) and re-grep the applied file for stale numbers/phrases ("two new dependencies", "files 9–10", "one allowed production addition") and for review-finding IDs that leaked into doc text ("B5 Option B").

## egm-resolve batch application (verified 2026-12-25, turgor header-bar round-01)

- Two-batch flow works well: mechanical edits first (diff-approved), then author decision gates one at a time (sole-tool-call ask_user_question), then a pending batch implementing the decisions (second diff-approved). 41 + 16 segment edits, zero mismatches.
- Edit scripts: segment-level OLD/NEW with exact-count assertions; the leftover check must allow OLD surviving inside its own NEW (append-style edits false-positive a naive "OLD must be gone" check). Source OLD strings from the CURRENT file state when batches stack on the same lines.
- Always count a phrase before assuming uniqueness — a "gloss at first use" target matched 2 lines, not 1; multi-line OLD strings are needed for wrapped lines (ASCII diagram footers).
- Post-application residual sweeps catch missed scopes (three ArrowBack mentions outside the original edit list) — sweep for stale phrases AND review-ID leakage before presenting each diff.
- Mid-loop custom author conventions (e.g. a new header-field label) need a follow-up gate showing concrete renderings as options — "call it X" stays ambiguous until the exact line is visible.
- Flag-but-don't-act observations (doc-convention tensions) at the diff gate; the author vetoes or ignores them there. Record all gate decisions in a scratchpad checklist after every gate.

## Parallel subagent scans (verified 2026-12-25, security-audit fleet run)

- 5 parallel children running long scans (lynis/vulnix/nmap/kube-bench over SSH) works well; have each child write its report incrementally — partial work survived when turns died.
- Transient model errors (ReadError, "Temporary failure in name resolution") kill child turns at random; retry via `tools.agents.send_message` telling the child to continue from files that already exist (recovered 4 failed turns). Children do not inherit instructions — keep missions self-contained and point them at a shared scope file first.
- Long commands inside children: `tools.process.start` + `tools.process.output`; children must stop their processes before finishing (verified 0 left running).
- Independent decisions can be bundled into one `ask_user_question` call with several questions (one per decision) — the EGM one-question-per-turn rule is an EGM convention, not a harness limit.
