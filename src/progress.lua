const ansi = require("ansi")
const format = require("tui.format")
const Live = require("tui.live")

--- One line of a progress display.
---@class tui.Task
---@field label string
---@field info string? # What it is doing: "building".
---@field done number? # Of `total`. Without one there is no bar.
---@field total number?
---@field isBytes boolean?
---@field startedAt number

---@class tui.TaskState
---@field label string?
---@field info string?
---@field done number?
---@field total number?
---@field isBytes boolean?

--- What a program is busy with: a line for every task, and one for all of them.
---
--- Nothing here runs by itself. The display is drawn when a task changes, or when `tick` is called.
---@class tui.Progress
---@field tasks tui.Task[]
---@field summary tui.Task? # The last line.
---@field private terminal tui.Terminal
---@field private live tui.Live
---@field private isUnicode boolean
---@field private startedAt number
---@field private drawnAt number
const Progress = {}
Progress.__index = Progress

--- What is done sooner is not shown at all, so that nothing flashes by.
const DELAY = 0.15
const INTERVAL = 0.08
const MAX_ROWS = 8
const BAR_WIDTH = 24
const SPINNER = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
const ASCII_SPINNER = { "|", "/", "-", "\\" }

---@param terminal tui.Terminal
function Progress.new(terminal)
	const now = terminal:now()
	return setmetatable({
		tasks = {}, terminal = terminal, live = Live.new(terminal), isUnicode = terminal:isUnicode(),
		startedAt = now, drawnAt = -math.huge,
	}, Progress)
end

--- A bar: `━━━━━━╸─────────`.
---@param ratio number # 0 to 1
---@param width integer
---@param isUnicode boolean
---@return string
function Progress.bar(ratio, width, isUnicode)
	const halves = math.floor(math.max(0, math.min(1, ratio)) * width * 2 + 0.5)
	const full = math.floor(halves / 2)
	const hasHalf = halves % 2 == 1 and isUnicode
	const filled = (isUnicode and "━" or "#"):rep(full) .. (hasHalf and "╸" or "")
	const rest = (isUnicode and "─" or "."):rep(width - full - (hasHalf and 1 or 0))
	return ansi.colorize("cyan", filled) .. ansi.colorize("gray", rest)
end

---@private
---@param label string
---@param state tui.TaskState?
---@return tui.Task
function Progress:newTask(label, state)
	const task = { label = label, startedAt = self.terminal:now() } ---@type tui.Task
	for key, value in pairs(state or {}) do task[key] = value end
	return task
end

--- Adds a line.
---@param label string
---@param state tui.TaskState?
---@return tui.Task
function Progress:add(label, state)
	const task = self:newTask(label, state)
	self.tasks[#self.tasks + 1] = task
	self:tick()
	return task
end

---@param task tui.Task
---@param state tui.TaskState
function Progress:update(task, state)
	for key, value in pairs(state) do task[key] = value end
	self:tick()
end

---@param task tui.Task
function Progress:remove(task)
	for index, other in ipairs(self.tasks) do
		if other == task then
			table.remove(self.tasks, index)
			break
		end
	end
	self:tick()
end

--- Sets the last line, which stands for all tasks.
---@param label string
---@param state tui.TaskState?
function Progress:summarize(label, state)
	const startedAt = self.summary and self.summary.startedAt
	self.summary = self:newTask(label, state)
	self.summary.startedAt = startedAt or self.startedAt
	self:tick()
end

---@private
---@param task tui.Task
---@param now number
---@param labelWidth integer
function Progress:line(task, now, labelWidth)
	const frames = self.isUnicode and SPINNER or ASCII_SPINNER
	const spinner = assert(frames[math.floor((now - self.startedAt) / INTERVAL) % #frames + 1])
	const parts = { ansi.colorize("cyan", spinner) .. " " .. ansi.pad(ansi.cut(task.label, labelWidth), labelWidth) }

	const done, total = task.done, task.total
	const hasTotal = done and total and total > 0
	if hasTotal then parts[#parts + 1] = Progress.bar(done / total, BAR_WIDTH, self.isUnicode) end

	const facts = {} ---@type string[]
	if done and task.isBytes then
		facts[1] = format.bytes(done) .. (hasTotal and " / " .. format.bytes(total) or "")
	elseif hasTotal then
		facts[1] = ("%d / %d"):format(done, total)
	end
	if task.info then facts[#facts + 1] = task.info end
	const elapsed = now - task.startedAt
	if elapsed >= 1 then facts[#facts + 1] = format.duration(elapsed) end
	if #facts > 0 then parts[#parts + 1] = ansi.colorize("gray", table.concat(facts, "  ")) end
	return table.concat(parts, "  ")
end

--- Draws again if enough time went by. Call it while waiting for something, so that it keeps moving.
function Progress:tick()
	const now = self.terminal:now()
	if now - self.startedAt < DELAY or now - self.drawnAt < INTERVAL then return end
	self.drawnAt = now

	const shown = {} ---@type tui.Task[]
	for index = 1, math.min(#self.tasks, MAX_ROWS) do shown[index] = self.tasks[index] end
	if self.summary then shown[#shown + 1] = self.summary end
	local labelWidth = 0
	for _, task in ipairs(shown) do labelWidth = math.max(labelWidth, ansi.width(task.label)) end
	labelWidth = math.min(labelWidth, math.floor(self.terminal:columns() / 3))

	const lines = {} ---@type string[]
	for _, task in ipairs(shown) do
		if task == self.summary and #self.tasks > MAX_ROWS then
			lines[#lines + 1] = ansi.colorize("gray", ("  and %d more"):format(#self.tasks - MAX_ROWS))
		end
		lines[#lines + 1] = self:line(task, now, labelWidth)
	end
	self.live:draw(lines)
end

--- Prints something above the display.
---@param print fun()
function Progress:above(print)
	self.live:clear()
	print()
	self.drawnAt = -math.huge
	self:tick()
end

--- Takes the display away. The caller says what came out of it.
---@return number seconds # Since it began.
function Progress:close()
	self.live:clear()
	return self.terminal:now() - self.startedAt
end

return Progress
