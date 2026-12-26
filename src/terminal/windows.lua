--- The names of functions and structs are our own: others may declare the same ones with other types.
const ffi = require("ffi")

ffi.cdef [[
	struct tui_key {
		int isDown;
		uint16_t repeats, code, scanCode, character;
		uint32_t controls;
	};
	struct tui_input { uint16_t kind; struct tui_key key; };
	struct tui_screen {
		int16_t width, height, x, y;
		uint16_t attributes;
		int16_t left, top, right, bottom, maxWidth, maxHeight;
	};

	int tui_isatty(int descriptor) __asm__("_isatty");
	void *tui_GetStdHandle(uint32_t which) __asm__("GetStdHandle");
	int tui_GetConsoleMode(void *handle, uint32_t *mode) __asm__("GetConsoleMode");
	int tui_SetConsoleMode(void *handle, uint32_t mode) __asm__("SetConsoleMode");
	int tui_ReadConsoleInputW(void *handle, struct tui_input *input, uint32_t size, uint32_t *count) __asm__("ReadConsoleInputW");
	int tui_GetConsoleScreenBufferInfo(void *handle, struct tui_screen *screen) __asm__("GetConsoleScreenBufferInfo");
	int tui_QueryPerformanceCounter(int64_t *count) __asm__("QueryPerformanceCounter");
	int tui_QueryPerformanceFrequency(int64_t *frequency) __asm__("QueryPerformanceFrequency");
]]

const kernel32 = ffi.load("kernel32")
const newCount = ffi.typeof("uint32_t[1]")
const newLong = ffi.typeof("int64_t[1]")
const newInput = ffi.typeof("struct tui_input[1]")
const newScreen = ffi.typeof("struct tui_screen")

const STDIN = kernel32.tui_GetStdHandle(0xFFFFFFF6)
const OUTPUTS = { kernel32.tui_GetStdHandle(0xFFFFFFF5), kernel32.tui_GetStdHandle(0xFFFFFFF4) }
const KEY_EVENT = 1
-- Echo, whole lines, and Ctrl+C as an interruption.
const COOKED = 0x7

const input, count, screen, long = newInput(), newCount(), newScreen(), newLong()
kernel32.tui_QueryPerformanceFrequency(long)
const frequency = tonumber(long[0])

--- What other terminals send for the keys which have no character.
---@type table<integer, string>
const SEQUENCES = {
	[0x21] = "\27[5~", [0x22] = "\27[6~", [0x23] = "\27[F", [0x24] = "\27[H",
	[0x25] = "\27[D", [0x26] = "\27[A", [0x27] = "\27[C", [0x28] = "\27[B", [0x2E] = "\27[3~",
}

const windows = {}

---@param descriptor integer
---@return boolean
function windows.isTerminal(descriptor)
	return ffi.C.tui_isatty(descriptor) ~= 0
end

---@param descriptor integer
---@return integer?
function windows.columns(descriptor)
	if kernel32.tui_GetConsoleScreenBufferInfo(OUTPUTS[descriptor], screen) == 0 then return nil end
	return screen.right - screen.left + 1
end

---@return number
function windows.now()
	kernel32.tui_QueryPerformanceCounter(long)
	return tonumber(long[0]) / frequency
end

---@return fun() restore
function windows.enterRaw()
	if kernel32.tui_GetConsoleMode(STDIN, count) == 0 then return function() end end
	const before = count[0]
	kernel32.tui_SetConsoleMode(STDIN, bit.band(before, bit.bnot(COOKED)))
	return function() kernel32.tui_SetConsoleMode(STDIN, before) end
end

-- One key is several bytes. The rest waits here.
local pending = ""

---@param code integer
local function encode(code)
	if code < 0x80 then return string.char(code) end
	if code < 0x800 then return string.char(0xC0 + bit.rshift(code, 6), 0x80 + bit.band(code, 63)) end
	if code < 0x10000 then
		return string.char(0xE0 + bit.rshift(code, 12), 0x80 + bit.band(bit.rshift(code, 6), 63), 0x80 + bit.band(code, 63))
	end
	return string.char(0xF0 + bit.rshift(code, 18), 0x80 + bit.band(bit.rshift(code, 12), 63),
		0x80 + bit.band(bit.rshift(code, 6), 63), 0x80 + bit.band(code, 63))
end

local highSurrogate = 0

---@return boolean ok # False when the input ended.
local function readEvent()
	if kernel32.tui_ReadConsoleInputW(STDIN, input, 1, count) == 0 then return false end
	const key = input[0].key
	if input[0].kind ~= KEY_EVENT or key.isDown == 0 then return true end
	const character = key.character
	if character >= 0xD800 and character < 0xDC00 then
		highSurrogate = character
	elseif character >= 0xDC00 and character < 0xE000 then
		pending = encode(0x10000 + (highSurrogate - 0xD800) * 0x400 + character - 0xDC00)
	else
		pending = SEQUENCES[key.code] or character ~= 0 and encode(character) or ""
	end
	return true
end

---@return integer? byte
function windows.readByte()
	while pending == "" do
		if not readEvent() then return nil end
	end
	const byte = pending:byte()
	pending = pending:sub(2)
	return byte
end

--- Whether the key being read has more bytes. All of them are there at once, so there is nothing to wait for.
---@param _milliseconds integer
---@return boolean
function windows.hasInput(_milliseconds)
	return pending ~= ""
end

return windows
