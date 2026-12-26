const test = require("lde-test")
const Fake = require("tests.lib.fake")
const Live = require("tui.live")
const Progress = require("tui.progress")
const format = require("tui.format")

test.it("lines are replaced, whether more or fewer", function()
	const terminal = Fake.new()
	terminal:write("before\n")
	const live = Live.new(terminal, true)
	live:draw({ "one", "two" })
	test.equal(terminal:screen(), "before\none\ntwo")
	test.equal(terminal.isCursorHidden, true)
	live:draw({ "a", "b", "c" })
	test.equal(terminal:screen(), "before\na\nb\nc")
	live:draw({ "z" })
	test.equal(terminal:screen(), "before\nz")
	live:clear()
	test.equal(terminal:screen(), "before\n")
	test.equal(terminal.isCursorHidden, false)
end)

test.it("a line never wraps", function()
	const terminal = Fake.new()
	terminal.width = 10
	Live.new(terminal):draw({ ("x"):rep(50), "é" })
	test.equal(terminal:screen(), "xxxxxxxx…\né")
end)

test.it("nothing is drawn where there is no screen", function()
	const terminal = Fake.new()
	terminal.isScreen = false
	const live = Live.new(terminal)
	live:draw({ "one" })
	live:clear()
	test.equal(terminal:screen(), "")
end)

test.it("what is done soon is never shown", function()
	const terminal = Fake.new()
	const progress = Progress.new(terminal)
	const task = progress:add("quick")
	terminal.time = 0.1
	progress:update(task, { info = "x" })
	progress:close()
	test.equal(terminal:screen(), "")
end)

test.it("shows tasks in columns, and the summary last", function()
	const terminal = Fake.new()
	const progress = Progress.new(terminal)
	const first = progress:add("lpeg", { info = "building" })
	progress:add("openssl", { done = 0, total = 4000000, isBytes = true })
	progress:summarize("Installing", { done = 1, total = 4 })
	terminal.time = 0.5
	progress:update(first, { info = "linking" })
	test.equal(terminal:screen(), table.concat({
		"⠦ lpeg        linking",
		"⠦ openssl     " .. ("─"):rep(24) .. "  0 B / 4.0 MB",
		"⠦ Installing  ━━━━━━" .. ("─"):rep(18) .. "  1 / 4",
	}, "\n"))
	terminal.time = 2.5
	progress:remove(first)
	test.truthy((terminal.rows[1] or ""):find("2.5 s", 1, true), "what takes long says how long: " .. (terminal.rows[1] or ""))
	test.equal(#terminal.rows, 2)
	test.equal(progress:close(), 2.5)
	test.equal(terminal:screen(), "")
end)

test.it("many tasks are counted, not listed", function()
	const terminal = Fake.new()
	const progress = Progress.new(terminal)
	for index = 1, 11 do progress:add("task " .. index) end
	progress:summarize("All")
	terminal.time = 1
	progress:tick()
	test.equal(#terminal.rows, 10)
	test.equal(terminal.rows[9], "  and 3 more")
	test.truthy((terminal.rows[10] or ""):find("All", 1, true))
end)

test.it("prints above the display", function()
	const terminal = Fake.new()
	const progress = Progress.new(terminal)
	progress:add("task")
	terminal.time = 1
	progress:tick()
	progress:above(|| -> terminal:write("line\n"))
	test.equal(terminal.rows[1], "line")
	test.truthy((terminal.rows[2] or ""):find("task", 1, true))
end)

test.it("a bar fills by halves", function()
	test.equal(Progress.bar(0, 4, true), "────")
	test.equal(Progress.bar(0.375, 4, true), "━╸──")
	test.equal(Progress.bar(1, 4, true), "━━━━")
	test.equal(Progress.bar(7, 4, true), "━━━━")
	test.equal(Progress.bar(0.5, 4, false), "##..")
end)

test.it("sizes and times are short", function()
	test.equal(format.bytes(999), "999 B")
	test.equal(format.bytes(591100), "591.1 KB")
	test.equal(format.bytes(5200000), "5.2 MB")
	test.equal(format.duration(0.0021), "2 ms")
	test.equal(format.duration(1.62), "1.6 s")
	test.equal(format.duration(75), "1 min 15 s")
end)
