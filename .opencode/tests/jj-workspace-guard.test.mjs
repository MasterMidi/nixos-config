import assert from "node:assert/strict"
import { test } from "node:test"
import { missingWorkspaceName } from "../plugins/jj-workspace-guard/guard.mjs"

const blocked = [
	"jj workspace forget",
	"jj workspace remove",
	"jj workspace forget --",
	"jj workspace forget ''",
	"jj workspace forget --quiet",
	"jj workspace forget --repository .",
	"jj workspace forget --repository=. --config 'ui.paginate=\"never\"'",
	"command /bin/jj -R .  'workspace' \"forget\"",
	"jj workspace forget 2>/dev/null",
	"jj 2>/dev/null workspace forget",
	"jj workspace forget # not a name",
	'jj workspace forget -- "$workspace"',
]

const allowed = [
	"jj workspace forget task",
	"jj workspace remove -- task",
	"jj workspace forget -- --quiet",
	"jj workspace forget --quiet task another-task",
	"jj workspace forget --repository . -- task",
	"jj workspace forget 'task with spaces'",
	'jj workspace forget "task\'s directory"',
	'jj workspace forget "task\\$name"',
	"jj workspace forget 2>/dev/null task",
	"jj workspace forget 2 >/dev/null",
	"jj workspace forget --help",
	"jj workspace list",
	"printf '%s' 'jj workspace forget'",
]

test("blocks cleanup without a literal workspace name", () => {
	for (const command of blocked) assert.equal(missingWorkspaceName(command), true, command)
})

test("does not block named cleanup or unrelated commands", () => {
	for (const command of allowed) assert.equal(missingWorkspaceName(command), false, command)
})
