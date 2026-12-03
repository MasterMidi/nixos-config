import { Plugin } from "@opencode/plugin"
import { missingWorkspaceName } from "./guard.mjs"

export default Plugin.define({
	id: "nixos.jj-workspace-guard",
	async setup(ctx) {
		await ctx.permission.hook("evaluate", (event) => {
			if (event.action !== "shell" || !event.resources.some(missingWorkspaceName)) return
			event.effect = "deny"
			event.message = "Name the workspace explicitly. Run `jj workspace list` to verify it, then use `jj workspace forget -- <name>` or `jj workspace remove -- <name>`. Without a name, forget targets the current workspace."
		})
	},
})
