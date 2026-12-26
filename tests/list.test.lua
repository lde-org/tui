const test = require("lde-test")
const Fake = require("tests.lib.fake")
const list = require("tui.list")
const prompt = require("tui.prompt")

---@param index integer
---@return string
local function line(index) return "line " .. index end

---@param keys string[]
---@param options { line: (fun(index: integer): string)?, onEnter: (fun(index: integer): boolean?)? }?
local function run(keys, options)
	const terminal = Fake.new(keys)
	const index = list({
		terminal = terminal, count = || -> 5, line = options?.line or line, height = 3, footer = "keys", onEnter = options?.onEnter,
	})
	return index, terminal
end

test.it("chooses with the arrows, around the ends", function()
	test.equal(run({ "down", "down", "enter" }), 3)
	test.equal(run({ "up", "enter" }), 5)
	test.equal(run({ "end", "down", "enter" }), 1)
	test.equal(run({ "j", "j", "k", "enter" }), 2)
	test.equal(run({ "2", "enter" }), 2)
	test.equal(run({ "pagedown", "enter" }), 4)
end)

test.it("leaves nothing on the screen, and gives the terminal back", function()
	const index, terminal = run({ "down", "escape" })
	test.equal(index, nil)
	test.equal(terminal:screen(), "")
	test.equal(terminal.isRaw, false)
	test.equal(terminal.isCursorHidden, false)
	const failed, wrong = pcall(run, { "x" }, { line = function() error("broken", 0) end })
	test.equal(failed, false)
	test.equal(wrong, "broken")
end)

test.it("scrolls, and says where it is", function()
	const terminal = Fake.new({ "down", "down", "down" })
	local shown = ""
	const readKey = terminal.readKey
	function terminal:readKey()
		shown = self:screen()
		return readKey(self)
	end
	list({ terminal = terminal, count = || -> 5, line = line, height = 3, header = "Title", footer = "keys" })
	test.equal(shown, "Title\n  line 2\n  line 3\n❯ line 4\n  2-4 of 5  keys")
end)

test.it("enter may do something and go on", function()
	const opened = {} ---@type integer[]
	const index = run({ "enter", "down", "enter", "q" }, { onEnter = function(at)
		opened[#opened + 1] = at
		return true
	end })
	test.equal(index, nil)
	test.deepEqual(opened, { 1, 2 })
end)

const choices = { { value = "lua", detail = "plain" }, { value = "teal", detail = "typed" } }

test.it("select shows only the answer afterwards", function()
	const terminal = Fake.new({ "up", "enter" })
	test.equal(prompt.select({ terminal = terminal, question = "Language", choices = choices, default = "teal" }), "lua")
	test.equal(terminal:screen(), "✓ Language  lua\n")
	const cancelled = Fake.new({ "ctrl+c" })
	test.equal(prompt.select({ terminal = cancelled, question = "Language", choices = choices }), nil)
	test.equal(cancelled:screen(), "x Language  cancelled\n")
end)

---@param name string
local function checkName(name) return name == "1" and "no digits" or nil end

test.it("ask takes the default, and asks again if the answer is wrong", function()
	test.equal(prompt.ask({ terminal = Fake.new({ "enter" }), question = "Name", default = "app" }), "app")
	test.equal(prompt.ask({ terminal = Fake.new({ " ", "x", " ", "enter" }), question = "Name", default = "app" }), "x")
	const terminal = Fake.new({ "enter", "1", "enter", "a", "enter" })
	const answer = prompt.ask({ terminal = terminal, question = "Name", check = checkName })
	test.equal(answer, "a")
	test.equal(terminal:screen(), "? Name  \nx an answer is needed\n? Name  1\nx no digits\n? Name  a\n")
	test.equal(prompt.ask({ terminal = Fake.new({ "ctrl+c" }), question = "Name", default = "app" }), nil)
	test.equal(prompt.ask({ terminal = Fake.new({}), question = "Name" }), nil)
end)
