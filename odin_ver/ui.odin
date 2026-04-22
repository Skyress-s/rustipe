package main

import "core:fmt"
import "core:strings"
import t "termcl"

set_default_style :: proc(screen: ^t.Screen) {
	t.reset_styles(screen)
	t.set_color_style(screen, nil, nil)
}

set_dim_style :: proc(screen: ^t.Screen) {
	t.set_text_style(screen, {.Dim})
	t.set_color_style(screen, t.Color_8.White, nil)
}

set_selected_style :: proc(screen: ^t.Screen) {
	t.set_color_style(screen, t.Color_8.Black, t.Color_8.White)
	t.set_text_style(screen, {})
}

set_yellow_style :: proc(screen: ^t.Screen) {
	t.set_color_style(screen, t.Color_8.Yellow, nil)
	t.set_text_style(screen, {})
}

draw_app :: proc(screen: ^t.Screen, app: ^App) {
	switch app.stage {
	case .RecipeSelection:
		draw_recipe_selection(screen, app)
	case .IngredientEdit:
		draw_ingredient_edit(screen, app)
	case .Done:
		draw_done(screen, app)
	}

	if app.popup != nil {
		draw_popup(screen, app.popup)
	}
	if app.ingredient_popup != nil {
		draw_ingredient_popup(screen, app.ingredient_popup)
	}
}

draw_recipe_selection :: proc(screen: ^t.Screen, app: ^App) {
	w := int(screen.cell_buffer.width)
	h := int(screen.cell_buffer.height)
	if h < 10 || w < 40 {
		return
	}

	left_w := w / 2
	right_w := w - left_w
	content_h := h - 2

	draw_box(screen, 0, 0, left_w, content_h, "Recipes", app.pane == .Left)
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
			set_selected_style(screen)
		} else {
			set_default_style(screen)
		}
		t.move_cursor(screen, uint(line_y), 2)
		t.write_string(screen, text)
	}

	draw_box(screen, left_w, 0, right_w, content_h, "Selected Recipes", app.pane == .Right)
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
			set_selected_style(screen)
		} else {
			set_default_style(screen)
		}
		t.move_cursor(screen, uint(line_y), uint(left_w + 2))
		t.write_string(screen, text)
	}

	set_dim_style(screen)
	t.move_cursor(screen, uint(h - 1), 0)
	help := "Enter: Add/Edit | Tab: Switch | Del: Remove | Ctrl+N: Next | Q: Quit"
	if len(help) > w {
		help = help[:w]
	}
	t.write_string(screen, help)
	for i := len(help); i < w; i += 1 {
		t.write_string(screen, " ")
	}
	set_default_style(screen)
}

draw_ingredient_edit :: proc(screen: ^t.Screen, app: ^App) {
	w := int(screen.cell_buffer.width)
	h := int(screen.cell_buffer.height)
	if h < 10 || w < 40 {
		return
	}

	left_w := w / 2
	right_w := w - left_w
	content_h := h - 2

	draw_box(screen, 0, 0, left_w, content_h, "Shopping List Ingredients", app.pane == .Left)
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
			set_selected_style(screen)
		} else {
			set_default_style(screen)
		}
		t.move_cursor(screen, uint(line_y), 2)
		t.write_string(screen, text)
	}

	draw_box(screen, left_w, 0, right_w, content_h, "Available Ingredients", app.pane == .Right)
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
			set_selected_style(screen)
		} else {
			set_default_style(screen)
		}
		t.move_cursor(screen, uint(line_y), uint(left_w + 2))
		t.write_string(screen, text)
	}

	set_dim_style(screen)
	t.move_cursor(screen, uint(h - 1), 0)
	help := "Enter: Edit/Add | Tab: Switch | Del: Remove | Ctrl+N: Generate | Q: Quit"
	if len(help) > w {
		help = help[:w]
	}
	t.write_string(screen, help)
	for i := len(help); i < w; i += 1 {
		t.write_string(screen, " ")
	}
	set_default_style(screen)
}

draw_done :: proc(screen: ^t.Screen, app: ^App) {
	w := int(screen.cell_buffer.width)
	h := int(screen.cell_buffer.height)
	text := fmt.tprintf("Shopping list saved to: %s\n\nPress 'q' to quit.", app.output_file)
	lines := strings.split_lines(text)
	defer delete(lines)
	start_y := h / 2 - len(lines) / 2
	set_default_style(screen)
	for line, i in lines {
		x := w / 2 - len(line) / 2
		if x < 0 { x = 0 }
		t.move_cursor(screen, uint(start_y + i), uint(x))
		t.write_string(screen, line)
	}
}

draw_popup :: proc(screen: ^t.Screen, popup: ^PopupState) {
	w := int(screen.cell_buffer.width)
	h := int(screen.cell_buffer.height)
	pw := w * 40 / 100
	if pw < 30 { pw = 30 }
	ph := 7
	px := (w - pw) / 2
	py := (h - ph) / 2

	clear_rect(screen, px, py, pw, ph)
	draw_box(screen, px, py, pw, ph, "Recipe Selection", false)

	instances_text := fmt.tprintf("Instances: %d", popup.instances)
	servings_text := fmt.tprintf("Servings: %d", popup.servings)

	if popup.selected_field == 0 {
		set_selected_style(screen)
	} else {
		set_default_style(screen)
	}
	t.move_cursor(screen, uint(py + 2), uint(px + 2))
	t.write_string(screen, instances_text)

	if popup.selected_field == 1 {
		set_selected_style(screen)
	} else {
		set_default_style(screen)
	}
	t.move_cursor(screen, uint(py + 3), uint(px + 2))
	t.write_string(screen, servings_text)

	set_dim_style(screen)
	t.move_cursor(screen, uint(py + 5), uint(px + 2))
	t.write_string(screen, "Up/Down: Adjust | Tab: Switch | Enter: Confirm | Esc: Cancel")
	set_default_style(screen)
}

draw_ingredient_popup :: proc(screen: ^t.Screen, popup: ^IngredientPopupState) {
	w := int(screen.cell_buffer.width)
	h := int(screen.cell_buffer.height)
	pw := w * 40 / 100
	if pw < 30 { pw = 30 }
	ph := 6
	px := (w - pw) / 2
	py := (h - ph) / 2

	clear_rect(screen, px, py, pw, ph)
	title := "Add Ingredient"
	if popup.is_editing {
		title = "Edit Ingredient"
	}
	draw_box(screen, px, py, pw, ph, title, false)

	amount_text := fmt.tprintf("Amount: %.2f %s", popup.amount, popup.unit)
	set_selected_style(screen)
	t.move_cursor(screen, uint(py + 2), uint(px + 2))
	t.write_string(screen, amount_text)

	set_dim_style(screen)
	t.move_cursor(screen, uint(py + 4), uint(px + 2))
	t.write_string(screen, "Up/Down: Adjust | Enter: Confirm | Esc: Cancel")
	set_default_style(screen)
}

draw_box :: proc(screen: ^t.Screen, x, y, width, height: int, title: string, active: bool) {
	if active {
		set_yellow_style(screen)
	} else {
		set_default_style(screen)
	}

	t.move_cursor(screen, uint(y), uint(x))
	t.write_string(screen, "+")
	for i := 0; i < width - 2; i += 1 {
		t.write_string(screen, "-")
	}
	t.write_string(screen, "+")

	t.move_cursor(screen, uint(y + height - 1), uint(x))
	t.write_string(screen, "+")
	for i := 0; i < width - 2; i += 1 {
		t.write_string(screen, "-")
	}
	t.write_string(screen, "+")

	for i := 1; i < height - 1; i += 1 {
		t.move_cursor(screen, uint(y + i), uint(x))
		t.write_string(screen, "|")
		t.move_cursor(screen, uint(y + i), uint(x + width - 1))
		t.write_string(screen, "|")
	}

	if title != "" {
		title_text := fmt.tprintf(" %s ", title)
		tx := x + 2
		if tx + len(title_text) > x + width - 2 {
			title_text = title_text[:min(len(title_text), width - 4)]
		}
		t.move_cursor(screen, uint(y), uint(tx))
		t.write_string(screen, title_text)
	}

	set_default_style(screen)
}

clear_rect :: proc(screen: ^t.Screen, x, y, width, height: int) {
	if width <= 0 || height <= 0 {
		return
	}
	spaces := strings.repeat(" ", width, context.temp_allocator)
	set_default_style(screen)
	for i := 0; i < height; i += 1 {
		t.move_cursor(screen, uint(y + i), uint(x))
		t.write_string(screen, spaces)
	}
}
