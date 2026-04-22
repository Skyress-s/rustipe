package main

import "core:fmt"
import "core:os"
import "core:strings"
import t "termcl"

AppStage :: enum {
	RecipeSelection,
	IngredientEdit,
	Done,
}

Pane :: enum {
	Left,
	Right,
}

PopupState :: struct {
	instances:      u32,
	servings:       u32,
	selected_field: int,
	recipe_name:    string,
}

IngredientPopupState :: struct {
	amount:          f64,
	unit:            string,
	ingredient_name: string,
	is_editing:      bool,
}

App :: struct {
	stage:                      AppStage,
	pane:                       Pane,
	recipes:                    [dynamic]struct {
		name:   string,
		recipe: Recipe,
	},
	selected_recipes:           [dynamic]SelectedRecipe,
	recipe_cursor:              int,
	selected_recipe_cursor:     int,
	ingredients:                [dynamic]struct {
		name:       string,
		ingredient: Ingredient,
	},
	shopping_ingredients:       [dynamic]ShoppingIngredient,
	ingredient_cursor:          int,
	shopping_ingredient_cursor: int,
	popup:                      ^PopupState,
	ingredient_popup:           ^IngredientPopupState,
	converter:                  UnitConverter,
	should_quit:                bool,
	output_file:                string,
}

app_new :: proc() -> (App, bool) {
	app := App {
		recipes              = list_recipes("recipes"),
		ingredients          = list_ingredients("ingredients"),
		selected_recipes     = make([dynamic]SelectedRecipe),
		shopping_ingredients = make([dynamic]ShoppingIngredient),
		converter            = init_converter(),
		output_file          = "shopping_list.md",
	}
	return app, true
}

app_destroy :: proc(app: ^App) {
	destroy_converter(&app.converter)
	for &item in app.recipes {
		for ing in item.recipe.ingredients {
			delete(ing.name)
			delete(ing.unit)
		}
		delete(item.recipe.ingredients)
		delete(item.recipe.name)
		delete(item.recipe.instructions)
	}
	delete(app.recipes)
	for &item in app.selected_recipes {
		for ing in item.recipe.ingredients {
			delete(ing.name)
			delete(ing.unit)
		}
		delete(item.recipe.ingredients)
		delete(item.recipe.name)
		delete(item.recipe.instructions)
	}
	delete(app.selected_recipes)
	for &item in app.ingredients {
		for conv in item.ingredient.conversions {
			delete(conv.from_unit)
			delete(conv.to_unit)
		}
		delete(item.ingredient.conversions)
		delete(item.ingredient.name)
		delete(item.ingredient.preferred_unit)
	}
	delete(app.ingredients)
	for &item in app.shopping_ingredients {
		delete(item.name)
		delete(item.unit)
		for s in item.sources {
			delete(s)
		}
		delete(item.sources)
	}
	delete(app.shopping_ingredients)
	if app.popup != nil {
		delete(app.popup.recipe_name)
		free(app.popup)
	}
	if app.ingredient_popup != nil {
		delete(app.ingredient_popup.unit)
		delete(app.ingredient_popup.ingredient_name)
		free(app.ingredient_popup)
	}
}

app_on_key :: proc(app: ^App, key: t.Keyboard_Input) {
	if app.popup != nil {
		handle_popup_key(app, key)
		return
	}
	if app.ingredient_popup != nil {
		handle_ingredient_popup_key(app, key)
		return
	}

	#partial switch key.key {
	case .Q:
		if key.mod == .None {
			app.should_quit = true
		}
	case .N:
		if key.mod == .Ctrl {
			next_stage(app)
		}
	case .Tab:
		if key.mod == .Shift {
			// BackTab handled here or below
			toggle_pane(app)
		} else if key.mod == .None {
			toggle_pane(app)
		}
	case .Arrow_Up:
		move_cursor_up(app)
	case .Arrow_Down:
		move_cursor_down(app)
	case .Enter:
		handle_enter(app)
	case .Backspace:
		handle_delete(app)
	case .Delete:
		handle_delete(app)
	case .C:
		if key.mod == .Ctrl {
			app.should_quit = true
		}
	case:
	}
}

toggle_pane :: proc(app: ^App) {
	app.pane = app.pane == .Left ? .Right : .Left
}

move_cursor_up :: proc(app: ^App) {
	switch app.stage {
	case .RecipeSelection:
		switch app.pane {
		case .Left:
			if app.recipe_cursor > 0 {
				app.recipe_cursor -= 1
			}
		case .Right:
			if app.selected_recipe_cursor > 0 {
				app.selected_recipe_cursor -= 1
			}
		}
	case .IngredientEdit:
		switch app.pane {
		case .Left:
			if app.shopping_ingredient_cursor > 0 {
				app.shopping_ingredient_cursor -= 1
			}
		case .Right:
			if app.ingredient_cursor > 0 {
				app.ingredient_cursor -= 1
			}
		}
	case .Done:
	}
}

move_cursor_down :: proc(app: ^App) {
	switch app.stage {
	case .RecipeSelection:
		switch app.pane {
		case .Left:
			if app.recipe_cursor + 1 < len(app.recipes) {
				app.recipe_cursor += 1
			}
		case .Right:
			if app.selected_recipe_cursor + 1 < len(app.selected_recipes) {
				app.selected_recipe_cursor += 1
			}
		}
	case .IngredientEdit:
		switch app.pane {
		case .Left:
			if app.shopping_ingredient_cursor + 1 < len(app.shopping_ingredients) {
				app.shopping_ingredient_cursor += 1
			}
		case .Right:
			if app.ingredient_cursor + 1 < len(app.ingredients) {
				app.ingredient_cursor += 1
			}
		}
	case .Done:
	}
}

handle_enter :: proc(app: ^App) {
	switch app.stage {
	case .RecipeSelection:
		switch app.pane {
		case .Left:
			if app.recipe_cursor < len(app.recipes) {
				name := app.recipes[app.recipe_cursor].name
				app.popup = new(PopupState)
				app.popup^ = PopupState {
					instances      = 1,
					servings       = 1,
					selected_field = 0,
					recipe_name    = strings.clone(name),
				}
			}
		case .Right:
			if app.selected_recipe_cursor < len(app.selected_recipes) {
				name := app.selected_recipes[app.selected_recipe_cursor].recipe.name
				app.popup = new(PopupState)
				app.popup^ = PopupState {
					instances      = 1,
					servings       = 1,
					selected_field = 0,
					recipe_name    = strings.clone(name),
				}
			}
		}
	case .IngredientEdit:
		switch app.pane {
		case .Left:
			if app.shopping_ingredient_cursor < len(app.shopping_ingredients) {
				ing := app.shopping_ingredients[app.shopping_ingredient_cursor]
				app.ingredient_popup = new(IngredientPopupState)
				app.ingredient_popup^ = IngredientPopupState {
					amount          = ing.amount,
					unit            = strings.clone(ing.unit),
					ingredient_name = strings.clone(ing.name),
					is_editing      = true,
				}
			}
		case .Right:
			if app.ingredient_cursor < len(app.ingredients) {
				name := app.ingredients[app.ingredient_cursor].name
				ing := app.ingredients[app.ingredient_cursor].ingredient
				// Check if already in shopping list
				found := false
				for item in app.shopping_ingredients {
					if item.name == name {
						found = true
						app.ingredient_popup = new(IngredientPopupState)
						app.ingredient_popup^ = IngredientPopupState {
							amount          = item.amount,
							unit            = strings.clone(item.unit),
							ingredient_name = strings.clone(name),
							is_editing      = true,
						}
						break
					}
				}
				if !found {
					app.ingredient_popup = new(IngredientPopupState)
					app.ingredient_popup^ = IngredientPopupState {
						amount          = 1.0,
						unit            = strings.clone(ing.preferred_unit),
						ingredient_name = strings.clone(name),
						is_editing      = false,
					}
				}
			}
		}
	case .Done:
	}
}

handle_delete :: proc(app: ^App) {
	switch app.stage {
	case .RecipeSelection:
		if app.pane == .Right && app.selected_recipe_cursor < len(app.selected_recipes) {
			// Clean up recipe strings before removing
			for ing in app.selected_recipes[app.selected_recipe_cursor].recipe.ingredients {
				delete(ing.name)
				delete(ing.unit)
			}
			delete(app.selected_recipes[app.selected_recipe_cursor].recipe.ingredients)
			delete(app.selected_recipes[app.selected_recipe_cursor].recipe.name)
			delete(app.selected_recipes[app.selected_recipe_cursor].recipe.instructions)
			ordered_remove(&app.selected_recipes, app.selected_recipe_cursor)
			if app.selected_recipe_cursor > 0 &&
			   app.selected_recipe_cursor >= len(app.selected_recipes) {
				app.selected_recipe_cursor -= 1
			}
		}
	case .IngredientEdit:
		if app.pane == .Left && app.shopping_ingredient_cursor < len(app.shopping_ingredients) {
			item := app.shopping_ingredients[app.shopping_ingredient_cursor]
			delete(item.name)
			delete(item.unit)
			for s in item.sources {
				delete(s)
			}
			delete(item.sources)
			ordered_remove(&app.shopping_ingredients, app.shopping_ingredient_cursor)
			if app.shopping_ingredient_cursor > 0 &&
			   app.shopping_ingredient_cursor >= len(app.shopping_ingredients) {
				app.shopping_ingredient_cursor -= 1
			}
		}
	case .Done:
	}
}

handle_popup_key :: proc(app: ^App, key: t.Keyboard_Input) {
	popup := app.popup
	if popup == nil {
		return
	}

	close_popup := false
	save := false

	#partial switch key.key {
	case .Escape:
		close_popup = true
	case .Enter:
		close_popup = true
		save = true
	case .Tab:
		popup.selected_field = (popup.selected_field + 1) % 2
	case .Arrow_Up, .Arrow_Right:
		switch popup.selected_field {
		case 0:
			popup.instances += 1
		case 1:
			popup.servings += 1
		}
	case .Arrow_Down, .Arrow_Left:
		switch popup.selected_field {
		case 0:
			if popup.instances > 1 {
				popup.instances -= 1
			}
		case 1:
			if popup.servings > 1 {
				popup.servings -= 1
			}
		}
	case:
	}

	if close_popup {
		if save {
			// Find the recipe
			recipe: Recipe
			found := false
			for item in app.recipes {
				if item.name == popup.recipe_name {
					recipe = item.recipe
					found = true
					break
				}
			}
			if found {
				selected := SelectedRecipe {
					recipe    = recipe,
					instances = popup.instances,
					servings  = popup.servings,
				}

				// Deep-clone recipe so selected_recipes owns its own memory
				selected.recipe.name = strings.clone(recipe.name)
				selected.recipe.instructions = strings.clone(recipe.instructions)
				selected.recipe.ingredients = make([dynamic]RecipeIngredient)
				for ing in recipe.ingredients {
					append(
						&selected.recipe.ingredients,
						RecipeIngredient {
							name = strings.clone(ing.name),
							amount = ing.amount,
							unit = strings.clone(ing.unit),
						},
					)
				}

				// Check if already exists
				pos := -1
				for i := 0; i < len(app.selected_recipes); i += 1 {
					if app.selected_recipes[i].recipe.name == popup.recipe_name {
						pos = i
						break
					}
				}
				if pos >= 0 {
					// Clean up old selected recipe (it owns its own clones)
					for ing in app.selected_recipes[pos].recipe.ingredients {
						delete(ing.name)
						delete(ing.unit)
					}
					delete(app.selected_recipes[pos].recipe.ingredients)
					delete(app.selected_recipes[pos].recipe.name)
					delete(app.selected_recipes[pos].recipe.instructions)
					app.selected_recipes[pos] = selected
				} else {
					append(&app.selected_recipes, selected)
				}
			}
		}
		delete(popup.recipe_name)
		free(popup)
		app.popup = nil
	}
}

handle_ingredient_popup_key :: proc(app: ^App, key: t.Keyboard_Input) {
	popup := app.ingredient_popup
	if popup == nil {
		return
	}

	close_popup := false
	save := false

	#partial switch key.key {
	case .Escape:
		close_popup = true
	case .Enter:
		close_popup = true
		save = true
	case .Arrow_Up, .Arrow_Right:
		popup.amount += 1.0
	case .Arrow_Down, .Arrow_Left:
		popup.amount = max(0.0, popup.amount - 1.0)
	case .Num_0:
		popup.amount = popup.amount * 10.0 + 0.0
	case .Num_1:
		popup.amount = popup.amount * 10.0 + 1.0
	case .Num_2:
		popup.amount = popup.amount * 10.0 + 2.0
	case .Num_3:
		popup.amount = popup.amount * 10.0 + 3.0
	case .Num_4:
		popup.amount = popup.amount * 10.0 + 4.0
	case .Num_5:
		popup.amount = popup.amount * 10.0 + 5.0
	case .Num_6:
		popup.amount = popup.amount * 10.0 + 6.0
	case .Num_7:
		popup.amount = popup.amount * 10.0 + 7.0
	case .Num_8:
		popup.amount = popup.amount * 10.0 + 8.0
	case .Num_9:
		popup.amount = popup.amount * 10.0 + 9.0
	case .Backspace:
		popup.amount = floor(popup.amount / 10.0)
	case:
	}

	if close_popup {
		if save && popup.amount > 0.0 {
			pos := -1
			for i := 0; i < len(app.shopping_ingredients); i += 1 {
				if app.shopping_ingredients[i].name == popup.ingredient_name {
					pos = i
					break
				}
			}
			if pos >= 0 {
				app.shopping_ingredients[pos].amount = popup.amount
				delete(app.shopping_ingredients[pos].unit)
				app.shopping_ingredients[pos].unit = strings.clone(popup.unit)
			} else {
				sources := make([dynamic]string)
				append(&sources, strings.clone("Manual"))
				append(
					&app.shopping_ingredients,
					ShoppingIngredient {
						name = strings.clone(popup.ingredient_name),
						amount = popup.amount,
						unit = strings.clone(popup.unit),
						sources = sources,
					},
				)
			}
		}
		delete(popup.unit)
		delete(popup.ingredient_name)
		free(popup)
		app.ingredient_popup = nil
	}
}

next_stage :: proc(app: ^App) {
	switch app.stage {
	case .RecipeSelection:
		generate_shopping_list(app)
		app.stage = .IngredientEdit
		app.pane = .Left
		app.ingredient_cursor = 0
		app.shopping_ingredient_cursor = 0
	case .IngredientEdit:
		if !save_shopping_list(app) {
			fmt.eprintln("Failed to save shopping list")
		}
		app.stage = .Done
	case .Done:
	}
}

generate_shopping_list :: proc(app: ^App) {
	// Clear old shopping ingredients
	for item in app.shopping_ingredients {
		delete(item.name)
		delete(item.unit)
		for s in item.sources {
			delete(s)
		}
		delete(item.sources)
	}
	clear(&app.shopping_ingredients)

	ing_map: map[string]struct {
		amount:  f64,
		unit:    string,
		sources: [dynamic]string,
	}
	defer delete(ing_map)

	for &selected in app.selected_recipes {
		scaled := scaled_ingredients(&selected)
		defer delete(scaled)

		for ing in scaled {
			entry, entry_ok := &ing_map[ing.name]
			assert(entry_ok)
			if entry.unit == "" {
				entry.unit = strings.clone(ing.unit)
			}

			converted_amount := ing.amount
			converted_unit := strings.clone(ing.unit)

			for &item in app.ingredients {
				if strings.to_lower(item.name, context.temp_allocator) ==
				   strings.to_lower(ing.name, context.temp_allocator) {
					ca, cu := convert_to_preferred(
						&app.converter,
						ing.amount,
						ing.unit,
						&item.ingredient,
					)
					converted_amount = ca
					delete(converted_unit)
					converted_unit = strings.clone(cu)
					break
				}
			}

			entry.amount += converted_amount
			delete(entry.unit)
			entry.unit = converted_unit

			source := fmt.tprintf(
				"%s (%.0f servings)",
				selected.recipe.name,
				total_servings(&selected),
			)
			found := false
			for s in entry.sources {
				if s == source {
					found = true
					break
				}
			}
			if !found {
				append(&entry.sources, strings.clone(source))
			}
		}
	}

	for name, info in ing_map {
		append(
			&app.shopping_ingredients,
			ShoppingIngredient {
				name = strings.clone(name),
				amount = info.amount,
				unit = strings.clone(info.unit),
				sources = info.sources,
			},
		)
	}

	// Sort by name
	for i := 0; i < len(app.shopping_ingredients); i += 1 {
		for j := i + 1; j < len(app.shopping_ingredients); j += 1 {
			if strings.compare(
				   app.shopping_ingredients[i].name,
				   app.shopping_ingredients[j].name,
			   ) >
			   0 {
				tmp := app.shopping_ingredients[i]
				app.shopping_ingredients[i] = app.shopping_ingredients[j]
				app.shopping_ingredients[j] = tmp
			}
		}
	}
}

save_shopping_list :: proc(app: ^App) -> bool {
	fd, err := os.open(
		app.output_file,
		os.O_WRONLY | os.O_CREATE | os.O_TRUNC,
		os.Permissions_Default_File,
	)
	if err != nil {
		return false
	}
	defer os.close(fd)

	write_str :: proc(fd: ^os.File, s: string) -> bool {
		_, werr := os.write(fd, transmute([]u8)s)
		return werr == nil
	}

	write_str(fd, "# Shopping List\n\n")
	write_str(fd, "Generated from recipes:\n\n")

	for &selected in app.selected_recipes {
		line := fmt.tprintf(
			"- %s (%d instances, %.0f servings total)\n",
			selected.recipe.name,
			selected.instances,
			total_servings(&selected),
		)
		write_str(fd, line)
	}

	write_str(fd, "\n## Ingredients\n\n")

	for ing in app.shopping_ingredients {
		line := fmt.tprintf("- %.2f %s %s\n", ing.amount, ing.unit, ing.name)
		write_str(fd, line)
	}

	write_str(fd, "\n---\n\n")
	write_str(fd, "### Sources\n\n")

	for ing in app.shopping_ingredients {
		if len(ing.sources) > 0 {
			sources_str := strings.join(ing.sources[:], ", ", context.temp_allocator)
			line := fmt.tprintf("**%s**: %s\n", ing.name, sources_str)
			write_str(fd, line)
		}
	}

	return true
}

ordered_remove :: proc(arr: ^$T/[dynamic]$E, index: int) {
	if index < 0 || index >= len(arr) {
		return
	}
	for i := index; i < len(arr) - 1; i += 1 {
		arr[i] = arr[i + 1]
	}
	pop(arr)
}

floor :: proc(x: f64) -> f64 {
	if x < 0 {
		return -floor(-x)
	}
	return f64(int(x))
}
