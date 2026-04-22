package main

import "core:fmt"
import "core:time"

main :: proc() {
	term_state, ok := enter_raw_mode()
	if !ok {
		fmt.eprintln("Failed to enter raw mode")
		return
	}
	defer leave_raw_mode(&term_state)

	enable_alt_screen()
	defer disable_alt_screen()
	hide_cursor()
	defer show_cursor()

	app, app_ok := app_new()
	if !app_ok {
		fmt.eprintln("Failed to initialize app")
		return
	}
	defer app_destroy(&app)

	tick_rate := time.Millisecond * 250
	last_tick := time.now()

	for !app.should_quit {
		draw_app(&app)

		elapsed := time.since(last_tick)
		remaining := tick_rate - elapsed
		if remaining < 0 {
			remaining = 0
		}
		timeout_ms := int(time.duration_milliseconds(remaining))
		if timeout_ms < 0 {
			timeout_ms = 0
		}

		event, has_event := poll_key(timeout_ms)
		if has_event {
			app_on_key(&app, event)
		}

		if time.since(last_tick) >= tick_rate {
			last_tick = time.now()
		}
	}
}
