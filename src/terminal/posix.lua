--- The names of functions and structs are our own: others may declare the same ones with other types.
const ffi = require("ffi")

const isLinux = jit.os == "Linux"

ffi.cdef([[
	struct tui_modes {
		]] .. (isLinux and [[
		uint32_t input, output, control, local_;
		uint8_t line, characters[32];
		uint32_t inputSpeed, outputSpeed;
		]] or jit.os == "OSX" and [[
		unsigned long input, output, control, local_;
		uint8_t characters[20];
		unsigned long inputSpeed, outputSpeed;
		]] or [[
		uint32_t input, output, control, local_;
		uint8_t characters[20];
		uint32_t inputSpeed, outputSpeed;
		]]) .. [[
	};
	struct tui_time { long seconds, nanoseconds; };
	struct tui_poll { int descriptor; short events, happened; };

	int tui_isatty(int descriptor) __asm__("isatty");
	int tui_tcgetattr(int descriptor, struct tui_modes *modes) __asm__("tcgetattr");
	int tui_tcsetattr(int descriptor, int when, const struct tui_modes *modes) __asm__("tcsetattr");
	int tui_ioctl(int descriptor, unsigned long request, ...) __asm__("ioctl");
	intptr_t tui_read(int descriptor, uint8_t *buffer, size_t size) __asm__("read");
	int tui_poll(struct tui_poll *entries, ]] .. (isLinux and "unsigned long" or "unsigned int") .. [[ count, int timeout) __asm__("poll");
	int tui_clock_gettime(int clock, struct tui_time *time) __asm__("clock_gettime");
]])

---@class tui.ffi.modes: ffi.cdata*
---@field input integer
---@field local_ integer
---@field characters table<integer, integer>

const newModes = ffi.typeof("struct tui_modes")
const newBytes = ffi.typeof("uint8_t[?]")
const newSize = ffi.typeof("uint16_t[4]")
const newTime = ffi.typeof("struct tui_time")
---@class tui.ffi.poll: ffi.cdata*
---@field descriptor integer
---@field events integer

---@class tui.ffi.time: ffi.cdata*
---@field seconds integer
---@field nanoseconds integer

const newPoll = ffi.typeof("struct tui_poll")

const POLLIN = 1
const TIOCGWINSZ = isLinux and 0x5413 or 0x40087468
-- A wrong number is not noticed: 1 is the time the process itself worked in FreeBSD.
const CLOCK_MONOTONIC = isLinux and 1 or jit.os == "OSX" and 6 or 4

const ECHO, ICRNL = 0x8, 0x100
const ICANON = isLinux and 0x2 or 0x100
const ISIG = isLinux and 0x1 or 0x80
const IEXTEN = isLinux and 0x8000 or 0x400
const IXON = isLinux and 0x400 or 0x200
const VMIN = isLinux and 6 or 16
const VTIME = isLinux and 5 or 17

const byte, size, time, entry = newBytes(1), newSize(), newTime() --[[@as tui.ffi.time]], newPoll() --[[@as tui.ffi.poll]]

const posix = {}

---@param descriptor integer
---@return boolean
function posix.isTerminal(descriptor)
	return ffi.C.tui_isatty(descriptor) ~= 0
end

---@param descriptor integer
---@return integer?
function posix.columns(descriptor)
	if ffi.C.tui_ioctl(descriptor, TIOCGWINSZ, size) ~= 0 then return nil end
	return size[1]
end

---@return number
function posix.now()
	ffi.C.tui_clock_gettime(CLOCK_MONOTONIC, time)
	return tonumber(time.seconds) + tonumber(time.nanoseconds) * 1e-9
end

---@return fun() restore
function posix.enterRaw()
	const before = newModes() --[[@as tui.ffi.modes]]
	-- A pipe has no modes, and its bytes arrive one by one anyway.
	if ffi.C.tui_tcgetattr(0, before) ~= 0 then return function() end end
	const raw = newModes(before) --[[@as tui.ffi.modes]]
	raw.input = bit.band(raw.input, bit.bnot(bit.bor(IXON, ICRNL)))
	raw.local_ = bit.band(raw.local_, bit.bnot(bit.bor(ECHO, ICANON, ISIG, IEXTEN)))
	raw.characters[VMIN], raw.characters[VTIME] = 1, 0
	ffi.C.tui_tcsetattr(0, 0, raw)
	return function() ffi.C.tui_tcsetattr(0, 0, before) end
end

---@return integer? byte
function posix.readByte()
	return ffi.C.tui_read(0, byte, 1) == 1 and byte[0] or nil
end

---@param milliseconds integer # To wait at most.
---@return boolean
function posix.hasInput(milliseconds)
	entry.descriptor, entry.events = 0, POLLIN
	return ffi.C.tui_poll(entry, 1, milliseconds) > 0
end

return posix
