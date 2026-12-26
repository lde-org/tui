--- Questions with a short answer.
const ansi = require("ansi")
const edit = require("tui.edit")
const list = require("tui.list")

const prompt = {}

---@param terminal tui.Terminal
---@param question string
---@param answer string?
local function answered(terminal, question, answer)
	const mark = answer and ansi.colorize("green", terminal:isUnicode() and "✓" or "+") or ansi.colorize("red", "x")
	terminal:write(mark .. " " .. question .. "  " .. (answer and ansi.colorize("cyan", answer) or ansi.colorize("gray", "cancelled")) .. "\n")
end

---@class tui.Choice
---@field value string
---@field detail string?

--- Lets the user choose one of a few answers.
---@param options { terminal: tui.Terminal, question: string, choices: tui.Choice[], default: string? }
---@return string? value # Nothing if cancelled.
function prompt.select(options)
	local width, selected = 0, 1
	for index, choice in ipairs(options.choices) do
		width = math.max(width, ansi.width(choice.value))
		if choice.value == options.default then selected = index end
	end
	const index = list({
		terminal = options.terminal,
		header = ansi.colorize("cyan", "?") .. " " .. ansi.colorize("bold", options.question),
		footer = "enter to choose, esc to cancel",
		selected = selected,
		count = function() return #options.choices end,
		line = function(at, isSelected)
			const choice = assert(options.choices[at])
			const value = ansi.pad(choice.value, width)
			return (isSelected and ansi.colorize("cyan", value) or value) .. "  " .. ansi.colorize("gray", choice.detail or "")
		end,
	})
	const choice = index and options.choices[index]
	answered(options.terminal, options.question, choice and choice.value)
	return choice and choice.value or nil
end

--- Asks for a line of text.
---@param options { terminal: tui.Terminal, question: string, default: string?, check: (fun(answer: string): string?)? } # `check` returns what is wrong with the answer.
---@return string? answer # Nothing if cancelled.
function prompt.ask(options)
	const terminal = options.terminal
	const default = options.default
	const text = ansi.colorize("cyan", "?") .. " " .. ansi.colorize("bold", options.question)
		.. (default and " " .. ansi.colorize("gray", "(" .. default .. ")") or "") .. "  "
	while true do
		const line, why = edit({ terminal = terminal, prompt = text })
		if why == "cancelled" or why == "ended" and not default then return nil end
		const typed = (line or ""):match("^%s*(.-)%s*$")
		const answer = typed ~= "" and typed or default
		const wrong = not answer and "an answer is needed" or options.check and options.check(answer)
		if not wrong then return answer end
		terminal:write(ansi.colorize("red", "x") .. " " .. wrong .. "\n")
	end
end

return prompt
