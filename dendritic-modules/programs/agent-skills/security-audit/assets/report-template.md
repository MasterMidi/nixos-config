# <area> audit — <YYYY-MM-DD>

- **Area:** <area name>
- **Auditor:** <area> subagent on `<target>` (host / repo / cluster)
- **Window:** <start>–<end> (<tz>) — **Status:** COMPLETE / PARTIAL
- **Targets:** <hosts / repo path / cluster, how reached>
- **Method notes:** <tools, versions, workarounds>

## Findings summary

| ID | Severity | Scope | Title | Status |
|----|----------|-------|-------|--------|
| <XX-NN> | <severity> | <scope> | <title> | open |

## Findings detail

### <XX-NN> — <title> (<severity>)
- **Scope:** <hosts/repo/cluster/folder>
- **Evidence:** <command + short excerpt + raw file path under reports/raw/<area>/>, or `path:line` for code findings
- **CWE:** <CWE-<n>, when applicable>
- **Verification:** <code areas: supported / conditional / needs_deployment_check / rejected + reason>
- **Assessment:** <why it matters; compromise indicator vs drift vs hygiene>
- **Recommendation:** <concrete fix; option/tool names marked "verify before applying">
- **Status:** open

## Not run / limitations

- `not run: <tool> — <reason>` for everything that failed or was out of scope.
