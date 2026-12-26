const test = require("lde-test")
const Fake = require("tests.lib.fake")
const edit = require("tui.edit")

---@param keys string[]
---@param options { terminal: tests.Fake?, history: string[]?, highlight: (fun(line: string): string)?, complete: (fun(line: string): string?)? }?
local function run(keys, options)
	const terminal = options?.terminal or Fake.new(keys)
	const line, why = edit({
		terminal = terminal, prompt = "> ", history = options?.history, highlight = options?.highlight, complete = options?.complete,
	})
	return line, why, terminal
end

test.it("returns the line, and leaves it on the screen", function()
	const line, why, terminal = run({ "h", "é", "y", "enter" })
	test.equal(line, "héy")
	test.equal(why, nil)
	test.equal(terminal:screen(), "> héy\n")
	test.equal(terminal.isRaw, false)
end)

test.it("tells a cancelled line from the end of the input", function()
	test.equal(select(2, run({ "a", "ctrl+c" })), "cancelled")
	test.equal(select(2, run({ "ctrl+d" })), "ended")
	test.equal(select(2, run({})), "ended")
	test.equal(run({ "a", "ctrl+d", "b", "enter" }), "ab", "Ctrl+D does nothing in a line")
end)

test.it("moves and changes text by characters, not bytes", function()
	test.equal(run({ "a", "é", "c", "left", "left", "x", "enter" }), "axéc")
	test.equal(run({ "é", "backspace", "backspace", "a", "enter" }), "a")
	test.equal(run({ "a", "é", "left", "delete", "delete", "enter" }), "a")
	test.equal(run({ "b", "home", "a", "end", "c", "enter" }), "abc")
	test.equal(run({ "left", "right", "a", "right", "enter" }), "a")
end)

test.it("erases words and halves of a line", function()
	const text = { "a", " ", "b", "c", " ", " " }
	local function with(...)
		const keys = {}
		for _, key in ipairs(text) do keys[#keys + 1] = key end
		for _, key in ipairs({ ... }) do keys[#keys + 1] = key end
		keys[#keys + 1] = "enter"
		return run(keys)
	end
	test.equal(with("ctrl+w"), "a ")
	test.equal(with("home", "right", "ctrl+k"), "a")
	test.equal(with("home", "right", "ctrl+u"), " bc  ")
end)

test.it("goes through the history and back to the new line", function()
	const history = { "one", "two" }
	test.equal(run({ "x", "up", "up", "up", "enter" }, { history = history }), "one")
	test.deepEqual(history, { "one", "two", "one" })
	test.equal(run({ "x", "up", "down", "down", "enter" }, { history = history }), "x")
	run({ "enter" }, { history = history })
	run({ "x", "enter" }, { history = history })
	test.equal(#history, 4, "neither empty lines nor the same one twice")
end)

test.it("shows what may follow and takes it with Tab", function()
	---@param line string
	const complete = line -> line == "pr" and "int" or nil
	const terminal = Fake.new({ "p", "r" })
	local shown = ""
	const readKey = terminal.readKey
	function terminal:readKey()
		shown = self:screen()
		return readKey(self)
	end
	run({}, { terminal = terminal, complete = complete })
	test.equal(shown, "> print")
	test.equal(run({ "p", "r", "tab", "enter" }, { complete = complete }), "print")
	const _line, _why, final = run({ "p", "r", "enter" }, { complete = complete })
	test.equal(final:screen(), "> pr\n", "what was not taken is gone")
	test.equal(run({ "p", "r", "left", "tab", "enter" }, { complete = complete }), "pr", "only at the end")
end)
