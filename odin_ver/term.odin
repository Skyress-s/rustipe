package main

import "core:os"
import "core:fmt"
import "core:strings"
import "core:mem"
import "core:sys/posix"
import "core:sys/linux"
import "core:time"

Winsize :: struct {
	ws_row:    u16,
	ws_col:    u16,
	ws_xpixel: u16,
	ws_ypixel: u16,
}

get_terminal_size :: proc() -> (width: int, height: int) {
	ws: Winsize
	ret := linux.ioctl(posix.STDOUT_FILENO, linux.TIOCGWINSZ, uintptr(&ws))
	if ret == 0 {
		return int(ws.ws_col), int(ws.ws_row)
	}
	return 80, 24
}

TermState :: struct {
	original: posix.termios,
}

enter_raw_mode :: proc() -> (TermState, bool) {
	state: TermState
	if posix.tcgetattr(posix.STDIN_FILENO, &state.original) != .OK {
		return state, false
	}

	raw := state.original
	raw.c_iflag &= ~{.IXON, .ICRNL, .INPCK, .ISTRIP, .BRKINT}
	raw.c_oflag &= ~{.OPOST}
	raw.c_cflag |= {.CS8}
	raw.c_lflag &= ~{.ECHO, .ICANON, .ISIG, .IEXTEN}
	raw.c_cc[.VMIN] = 0
	raw.c_cc[.VTIME] = 1

	if posix.tcsetattr(posix.STDIN_FILENO, .TCSAFLUSH, &raw) != .OK {
		return state, false
	}

	return state, true
}

leave_raw_mode :: proc(state: ^TermState) {
	posix.tcsetattr(posix.STDIN_FILENO, .TCSAFLUSH, &state.original)
}

enable_alt_screen :: proc() {
	fmt.print("\x1b[?1049h")
}
disable_alt_screen :: proc() {
	fmt.print("\x1b[?1049l")
}

hide_cursor :: proc() {
	fmt.print("\x1b[?25l")
}
show_cursor :: proc() {
	fmt.print("\x1b[?25h")
}

clear_screen :: proc() {
	fmt.print("\x1b[2J\x1b[H")
}

move_cursor :: proc(x, y: int) {
	fmt.printf("\x1b[%d;%dH", y+1, x+1)
}

set_color :: proc(fg: int, bg: int = -1) {
	if bg >= 0 {
		fmt.printf("\x1b[38;5;%dm\x1b[48;5;%dm", fg, bg)
	} else {
		fmt.printf("\x1b[38;5;%dm", fg)
	}
}

reset_color :: proc() {
	fmt.print("\x1b[0m")
}

set_reverse :: proc() {
	fmt.print("\x1b[7m")
}

set_bold :: proc() {
	fmt.print("\x1b[1m")
}

KeyCode :: enum {
	Unknown,
	Char,
	Up,
	Down,
	Left,
	Right,
	Enter,
	Tab,
	BackTab,
	Backspace,
	Delete,
	Escape,
	CtrlC,
	CtrlN,
}

KeyEvent :: struct {
	code:      KeyCode,
	char:      u8,
	ctrl:      bool,
}

read_key :: proc() -> (KeyEvent, bool) {
	buf: [4]u8
	n, err := os.read(os.stdin, buf[:])
	if err != nil || n == 0 {
		return {}, false
	}

	if n == 1 {
		b := buf[0]
		switch b {
		case 0x09:
			return KeyEvent{code = .Tab}, true
		case 0x0D, 0x0A:
			return KeyEvent{code = .Enter}, true
		case 0x1B:
			return KeyEvent{code = .Escape}, true
		case 0x7F:
			return KeyEvent{code = .Backspace}, true
		case 0x03:
			return KeyEvent{code = .CtrlC, ctrl = true}, true
		case 0x0E:
			return KeyEvent{code = .CtrlN, ctrl = true}, true
		case:
			if b >= 1 && b <= 26 {
				return KeyEvent{code = .Char, char = b + 0x60, ctrl = true}, true
			}
			if b >= 32 && b <= 126 {
				return KeyEvent{code = .Char, char = b}, true
			}
			return KeyEvent{code = .Unknown}, true
		}
	}

	if n == 3 && buf[0] == 0x1B && buf[1] == 0x5B {
		switch buf[2] {
		case 0x41:
			return KeyEvent{code = .Up}, true
		case 0x42:
			return KeyEvent{code = .Down}, true
		case 0x43:
			return KeyEvent{code = .Right}, true
		case 0x44:
			return KeyEvent{code = .Left}, true
		case 0x5A:
			return KeyEvent{code = .BackTab}, true
		case 0x33:
			// ESC [ 3 ~ is Delete
			// Need to read one more byte (~)
			extra: [1]u8
			os.read(os.stdin, extra[:])
			return KeyEvent{code = .Delete}, true
		}
	}

	if n >= 2 && buf[0] == 0x1B && buf[1] == 0x5B {
		// ESC [ sequences
		if n >= 3 {
			if buf[2] == 0x33 && n >= 4 && buf[3] == 0x7E {
				return KeyEvent{code = .Delete}, true
			}
		}
	}

	return KeyEvent{code = .Unknown}, true
}

poll_key :: proc(timeout_ms: int) -> (KeyEvent, bool) {
	// Simple polling: try to read with small sleeps
	// Since we set VTIME=1 in termios (100ms timeout), read_key will return quickly if no data
	// We'll do a busy poll for simplicity
	start := time.now()
	for {
		event, ok := read_key()
		if ok && event.code != .Unknown {
			return event, true
		}
		elapsed := time.duration_milliseconds(time.since(start))
		if int(elapsed) >= timeout_ms {
			return {}, false
		}
		time.sleep(time.Millisecond)
	}
}
