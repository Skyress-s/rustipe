package main

import back "back"
import "core:fmt"
import t "termcl"
import tb "termcl/term"

main :: proc() {

	when ODIN_DEBUG == true {
		// Tracking Allocator
		track: back.Tracking_Allocator
		back.tracking_allocator_init(&track, context.allocator)
		defer back.tracking_allocator_destroy(&track)

		context.allocator = back.tracking_allocator(&track)
		defer back.tracking_allocator_print_results(&track)

		// Assertion backtrace
		context.assertion_failure_proc = back.assertion_failure_proc

		// Segfault backtrace
		back.register_segfault_handler()
	}

	screen := t.init_screen(tb.VTABLE)
	defer t.destroy_screen(&screen)
	t.set_term_mode(&screen, .Raw)

	app, app_ok := app_new()
	if !app_ok {
		fmt.eprintln("Failed to initialize app")
		return
	}
	defer app_destroy(&app)

	for !app.should_quit {
		t.clear(&screen, .Everything)
		draw_app(&screen, &app)
		t.blit(&screen)

		input := t.read_blocking(&screen)
		if kb, ok := input.(t.Keyboard_Input); ok {
			app_on_key(&app, kb)
		}
	}
}
