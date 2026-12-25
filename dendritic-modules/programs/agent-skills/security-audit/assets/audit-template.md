# Fleet security audit — <YYYY-MM-DD>

- **Date / auditor / scope / companion files / status** (audit-only; no fixes applied)

## 1. Executive summary

Finding counts by severity and area. Whether compromise indicators were found.
Items needing human confirmation (drift vs persistence). Top actions, ordered,
with finding IDs.

## 2. Scope & method

Targets table (host | access | addresses | role | scanned). Areas & tools table.
Authorization & safety summary (read-only, ephemeral tools, scan depth, kubectl
read-only, no secrets in artifacts).

## 3. Limitations

Point-in-time; no UDP unless authorized; offline hosts; self-scan caveats;
tool false-positive caveats (vulnix name-match, kube-bench k3s layout); anything
not run.

## 4. Critical findings (<n>) — full detail

One subsection per critical finding: what, evidence, why it matters,
recommendation, source pointer.

## 5–8. High / Medium / Low / Info findings

Tables: | ID | Scope | Title | Recommendation (abridged) | Source |

## 9. Cross-cutting themes

Findings appearing in several areas — cross-reference, do not duplicate.

## 10. Remediation plan

Phased (contain → host hardening → network → platform-specific → repo/process),
every item referencing finding IDs.

## 11. Artifact-policy warning

If raw outputs live inside a repo with a public remote: warn before any push;
state the gitignore/untrack + sops-archive mitigation applied in Phase 3.

## 12. Fix-pass contract

Pointer to SKILL.md "Fix-pass contract" + findings.json schema.

## 13. Artifact index

Tree of the output directory.

## Appendix — subagent completion summaries

One short paragraph per area (verbatim highlights from their final messages).
