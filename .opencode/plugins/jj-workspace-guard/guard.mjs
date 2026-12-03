// OpenCode supplies individual shell command resources, retaining their original quoting.
function tokenizeShellCommand(resource) {
	const tokens = []
	const fragment = /'([^']*)'|"((?:\\[\s\S]|[^"\\])*)"|\\([\s\S])|([^\s'"\\<>;&|()]+)/y
	const redirect = /(?:&>>?|<<<|<<-?|>>|<>|>&|<&|>\||[<>])/y
	let token
	let redirectTarget = false
	for (let offset = 0; offset < resource.length;) {
		const char = resource[offset]
		if (/[\s]/.test(char)) {
			token = undefined
			offset++
			continue
		}
		redirect.lastIndex = offset
		if (redirect.test(resource)) {
			if (token?.isRedirectFdCandidate && tokens.at(-1) === token) tokens.pop()
			token = undefined
			redirectTarget = true
			offset = redirect.lastIndex
			continue
		}
		if (/[;&|()]/.test(char) || (char === "#" && !token)) break
		fragment.lastIndex = offset
		const part = fragment.exec(resource)
		if (!part) break
		offset = fragment.lastIndex
		const [, single, double, escaped, bare] = part
		if (escaped === "\n") continue
		if (!token) {
			token = { text: "", literal: true, isRedirectFdCandidate: true }
			if (!redirectTarget) tokens.push(token)
			redirectTarget = false
		}
		token.isRedirectFdCandidate &&= /^\d+$/.test(bare ?? "")
		if (double !== undefined && /^(?:\\[\s\S]|[^\\$`])*[$`]/.test(double)) token.literal = false
		if (bare !== undefined && (/[$`*?\[\]{}]/.test(bare) || (token.text === "" && bare.startsWith("~")))) token.literal = false
		token.text += single ?? double?.replace(/\\([$`"\\\n])/g, (_, c) => c === "\n" ? "" : c) ?? escaped ?? bare
	}
	return tokens
}

const globalOptionsWithSeparateValue = new Set(["-R", "--repository", "--at-operation", "--at-op", "--color", "--config", "--config-file"])

export function missingWorkspaceName(resource) {
	const argv = tokenizeShellCommand(resource)
	let i = 0
	while (/^(?:command|exec|env|[A-Za-z_][A-Za-z_0-9]*=.*)$/.test(argv[i]?.text ?? "")) i++
	if (argv[i]?.text === "--" && i > 0) i++
	if (!/(?:^|\/)jj$/.test(argv[i++]?.text ?? "")) return false

	let stage = 0
	let positionalOnly = false
	let uncertainFlags = false
	for (; i < argv.length; i++) {
		const { text, literal } = argv[i]
		if (!positionalOnly && text.startsWith("-") && text !== "-") {
			if (text === "--") positionalOnly = true
			else if (text === "--help" || text === "-h") return false
			else if (globalOptionsWithSeparateValue.has(text)) i++
			continue
		}
		if (stage === 0 && text !== "workspace") return false
		if (stage === 1 && text !== "forget" && text !== "remove") return false
		if (stage === 2) {
			if (literal && text.length > 0 && (!uncertainFlags || positionalOnly)) return false
			if (!literal && !positionalOnly) uncertainFlags = true
		} else {
			stage++
		}
	}
	return stage === 2
}
