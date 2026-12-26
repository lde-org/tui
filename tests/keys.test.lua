const test = require("lde-test")
const keys = require("tui.keys")

---@param text string
local function readAll(text)
	local at = 0
	const found = {}
	while true do
		const key = keys.read(function()
			at = at + 1
			return text:byte(at)
		end, function() return at < #text end)
		if not key then return found end
		found[#found + 1] = key
	end
end

test.it("characters are keys, whole ones", function()
	test.deepEqual(readAll("aé✓🔧 "), { "a", "é", "✓", "🔧", " " })
end)

test.it("knows the sequences of different terminals", function()
	test.deepEqual(readAll("\27[A\27OB\27[1;5C\27[D"), { "up", "down", "right", "left" })
	test.deepEqual(readAll("\27[H\27[1~\27OF\27[4~\27[3~\27[5~\27[6~"), { "home", "home", "end", "end", "delete", "pageup", "pagedown" })
	test.deepEqual(readAll("\27[200~a"), { "unknown", "a" }, "one it does not know leaves nothing behind")
end)

test.it("escape alone is a key, too", function()
	test.deepEqual(readAll("\27"), { "escape" })
	test.deepEqual(readAll("\27b"), { "b" }, "with Alt")
end)

test.it("knows control characters", function()
	test.deepEqual(readAll("\3\4\r\n\t\127\8"), { "ctrl+c", "ctrl+d", "enter", "enter", "tab", "backspace", "backspace" })
end)
