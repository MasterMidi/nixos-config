# ideas.txt parking-lot convention

Michael keeps an `ideas.txt` at the project root in several projects
(laya-mta-mailtag, print-orders, 3d-prints; turgor added 2026-12-24).
Convention stated 2026-12-24: when an idea comes up that is deliberately out of
scope for the current task, park it as a plain-text line in that project's
`ideas.txt` instead of expanding the current task's scope — keeps scope simple
without losing the ideas. Michael handles parked ideas himself later; do not
implement them unprompted. Format in most projects: plain paragraphs separated
by blank lines, lowercase imperative style, no header.

- Update 2026-12-26 (turgor): requested by Michael — ideas.txt made local-only (added to .git/info/exclude, which jj honors; purged from all jj history via untrack + rewrite). File stays on disk; parking-lot convention unchanged. Future sessions in turgor: ideas.txt is intentionally untracked and ignored — never add it to a commit.
