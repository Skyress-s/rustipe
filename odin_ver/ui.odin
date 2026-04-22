package main

import "core:fmt"
import "core:strings"
import "core:os"

Color :: enum {
	Default,
	Black,
	Red,
	Green,
	Yellow,
	Blue,
	Magenta,
	Cyan,
	White,
	Gray,
}

set_fg :: proc(c: Color) {
	switch c {
	case .Black:   fmt.print("\x1b[30m")
	case .Red:     fmt.print("\x1b[31m")
	case .Green:   fmt.print("\x1b[32m")
	case .Yellow:  fmt.print("\x1b[33m")
	case .Blue:    fmt.print("\x1b[34m")
	case .Magenta: fmt.print("\x1b[35m")
	case .Cyan:    fmt.print("\x1b[36m")
	case .White:   fmt.print("\x1b[37m")
	case .Gray:    fmt.print("\x1b[90m")
	case .Default: fmt.print("\x1b[39m")
	}
}

set_bg :: proc(c: Color) {
	switch c {
	case .Black:   fmt.print("\x1b[40m")
	case .Red:     fmt.print("\x1b[41m")
	case .Green:   fmt.print("\x1b[42m")
	case .Yellow:  fmt.print("\x1b[43m")
	case .Blue:    fmt.print("\x1b[44m")
	case .Magenta: fmt.print("\x1b[45m")
	case .Cyan:    fmt.print("\x1b[46m")
	case .White:   fmt.print("\x1b[47m")
	case .Gray:    fmt.print("\x1b[100m")
	case .Default: fmt.print("\x1b[49m")
	}
}

draw_text :: proc(x, y: int, text: string, fg: Color = .Default, bg: Color = .Default, reverse := false) {
	move_cursor(x, y)
	if reverse {
		fmt.print("\x1b[7m")
	}
	set_fg(fg)
	if bg != .Default {
		set_bg(bg)
	}
	fmt.print(text)
	reset_color()
}

draw_hline :: proc(x, y, width: int, ch := '-') {
	move_cursor(x, y)
	for i := 0; i < width; i += 1 {
		fmt.print(ch)
	}
}

draw_vline :: proc(x, y, height: int, ch := '|') {
	for i := 0; i < height; i += 1 {
		move_cursor(x, y + i)
		fmt.print(ch)
	}
}

draw_box :: proc(x, y, width, height: int, title: string = "", fg: Color = .Default) {
	set_fg(fg)
	// top
	move_cursor(x, y)
	fmt.print("+")
	for i := 0; i < width - 2; i += 1 {
		fmt.print("-")
	}
	fmt.print("+")

	// bottom
	move_cursor(x, y + height - 1)
	fmt.print("+")
	for i := 0; i < width - 2; i += 1 {
		fmt.print("-")
	}
	fmt.print("+")

	// sides
	for i := 1; i < height - 1; i += 1 {
		move_cursor(x, y + i)
		fmt.print("|")
		move_cursor(x + width - 1, y + i)
		fmt.print("|")
	}

	if title != "" {
		title_text := fmt.tprintf(" %s ", title)
		tx := x + 2
		if tx + len(title_text) > x + width - 2 {
			title_text = title_text[:min(len(title_text), width - 4)]
		}
		move_cursor(tx, y)
		fmt.print(title_text)
	}

	reset_color()
}

clear_rect :: proc(x, y, width, height: int) {
	spaces := strings.repeat(" ", width, context.temp_allocator)
	for i := 0; i < height; i += 1 {
		move_cursor(x, y + i)
		fmt.print(spaces)
	}
}

fill_rect :: proc(x, y, width, height: int, bg: Color = .Default) {
	set_bg(bg)
	spaces := strings.repeat(" ", width, context.temp_allocator)
	for i := 0; i < height; i += 1 {
		move_cursor(x, y + i)
		fmt.print(spaces)
	}
	reset_color()
}

// Drawing the app UI

draw_app :: proc(app: ^App) {
	clear_screen()
	switch app.stage {
	case .RecipeSelection:
		draw_recipe_selection(app)
	case .IngredientEdit:
		draw_ingredient_edit(app)
	case .Done:
		draw_done(app)
	}

	if app.popup != nil {
		draw_popup(app.popup)
	}
	if app.ingredient_popup != nil {
		draw_ingredient_popup(app.ingredient_popup)
	}
}

draw_recipe_selection :: proc(app: ^App) {
	w, h := get_terminal_size()
	if h < 10 || w < 40 {
		return
	}

	left_w := w / 2
	right_w := w - left_w
	content_h := h - 2

	// Left pane - Recipes
	left_fg: Color = .Default
	if app.pane == .Left {
		left_fg = .Yellow
	}
	draw_box(0, 0, left_w, content_h, "Recipes", left_fg)
	for i := 0; i < len(app.recipes); i += 1 {
		item := app.recipes[i]
		line_y := 1 + i
		if line_y >= content_h - 1 {
			break
		}
		text := fmt.tprintf("%s (%d servings)", item.name, item.recipe.servings)
		if len(text) > left_w - 4 {
			text = text[:left_w - 4]
		}
		if i == app.recipe_cursor {
			draw_text(2, line_y, text, .Black, .White, true)
		} else {
			draw_text(2, line_y, text)
		}
	}

	// Right pane - Selected Recipes
	right_fg: Color = .Default
	if app.pane == .Right {
		right_fg = .Yellow
	}
	draw_box(left_w, 0, right_w, content_h, "Selected Recipes", right_fg)
	for i := 0; i < len(app.selected_recipes); i += 1 {
		sr := &app.selected_recipes[i]
		line_y := 1 + i
		if line_y >= content_h - 1 {
			break
		}
		text := fmt.tprintf("%s (%dx, %.0f servings)", sr.recipe.name, sr.instances, total_servings(sr))
		if len(text) > right_w - 4 {
			text = text[:right_w - 4]
		}
		if i == app.selected_recipe_cursor {
			draw_text(left_w + 2, line_y, text, .Black, .White, true)
		} else {
			draw_text(left_w + 2, line_y, text)
		}
	}

	// Help bar
	set_fg(.Gray)
	move_cursor(0, h - 1)
	help := "Enter: Add/Edit | Tab: Switch | Del: Remove | Ctrl+N: Next | Q: Quit"
	if len(help) > w {
		help = help[:w]
	}
	fmt.print(help)
	for i := len(help); i < w; i += 1 {
		fmt.print(" ")
	}
	reset_color()
}

draw_ingredient_edit :: proc(app: ^App) {
	w, h := get_terminal_size()
	if h < 10 || w < 40 {
		return
	}

	left_w := w / 2
	right_w := w - left_w
	content_h := h - 2

	// Left pane - Shopping List
	left_fg: Color = .Default
	if app.pane == .Left {
		left_fg = .Yellow
	}
	draw_box(0, 0, left_w, content_h, "Shopping List Ingredients", left_fg)
	for i := 0; i < len(app.shopping_ingredients); i += 1 {
		ing := app.shopping_ingredients[i]
		line_y := 1 + i
		if line_y >= content_h - 1 {
			break
		}
		text := fmt.tprintf("%.2f %s %s", ing.amount, ing.unit, ing.name)
		if len(text) > left_w - 4 {
			text = text[:left_w - 4]
		}
		if i == app.shopping_ingredient_cursor {
			draw_text(2, line_y, text, .Black, .White, true)
		} else {
			draw_text(2, line_y, text)
		}
	}

	// Right pane - Available Ingredients
	right_fg: Color = .Default
	if app.pane == .Right {
		right_fg = .Yellow
	}
	draw_box(left_w, 0, right_w, content_h, "Available Ingredients", right_fg)
	for i := 0; i < len(app.ingredients); i += 1 {
		item := app.ingredients[i]
		line_y := 1 + i
		if line_y >= content_h - 1 {
			break
		}
		text := fmt.tprintf("%s (preferred: %s)", item.name, item.ingredient.preferred_unit)
		if len(text) > right_w - 4 {
			text = text[:right_w - 4]
		}
		if i == app.ingredient_cursor {
			draw_text(left_w + 2, line_y, text, .Black, .White, true)
		} else {
			draw_text(left_w + 2, line_y, text)
		}
	}

	// Help bar
	set_fg(.Gray)
	move_cursor(0, h - 1)
	help := "Enter: Edit/Add | Tab: Switch | Del: Remove | Ctrl+N: Generate | Q: Quit"
	if len(help) > w {
		help = help[:w]
	}
	fmt.print(help)
	for i := len(help); i < w; i += 1 {
		fmt.print(" ")
	}
	reset_color()
}

draw_done :: proc(app: ^App) {
	w, h := get_terminal_size()
	clear_screen()
	text := fmt.tprintf("Shopping list saved to: %s\n\nPress 'q' to quit.", app.output_file)
	lines := strings.split_lines(text)
	defer delete(lines)
	start_y := h / 2 - len(lines) / 2
	for line, i in lines {
		x := w / 2 - len(line) / 2
		if x < 0 { x = 0 }
		draw_text(x, start_y + i, line)
	}
}

draw_popup :: proc(popup: ^PopupState) {
	w, h := get_terminal_size()
	pw := w * 40 / 100
	ph := 7
	if pw < 30 { pw = 30 }
	px := (w - pw) / 2
	py := (h - ph) / 2

	clear_rect(px, py, pw, ph)
	draw_box(px, py, pw, ph, "Recipe Selection")

	instances_text := fmt.tprintf("Instances: %d", popup.instances)
	servings_text := fmt.tprintf("Servings: %d", popup.servings)

	if popup.selected_field == 0 {
		draw_text(px + 2, py + 2, instances_text, .Black, .White, true)
		draw_text(px + 2, py + 3, servings_text)
	} else {
		draw_text(px + 2, py + 2, instances_text)
		draw_text(px + 2, py + 3, servings_text, .Black, .White, true)
	}

	draw_text(px + 2, py + 5, "Up/Down: Adjust | Tab: Switch | Enter: Confirm | Esc: Cancel", .Gray)
}

draw_ingredient_popup :: proc(popup: ^IngredientPopupState) {
	w, h := get_terminal_size()
	pw := w * 40 / 100
	ph := 6
	if pw < 30 { pw = 30 }
	px := (w - pw) / 2
	py := (h - ph) / 2

	clear_rect(px, py, pw, ph)
	title := "Add Ingredient"
	if popup.is_editing {
		title = "Edit Ingredient"
	}
	draw_box(px, py, pw, ph, title)

	amount_text := fmt.tprintf("Amount: %.2f %s", popup.amount, popup.unit)
	draw_text(px + 2, py + 2, amount_text, .Black, .White, true)
	draw_text(px + 2, py + 4, "Up/Down: Adjust | Enter: Confirm | Esc: Cancel", .Gray)
}
