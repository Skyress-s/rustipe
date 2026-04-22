package main

import "core:os"
import "core:fmt"
import "core:strings"
import "core:strconv"

load_recipe :: proc(path: string) -> (Recipe, bool) {
	data, err := os.read_entire_file_from_path(path, context.allocator)
	if err != nil {
		fmt.eprintf("Failed to read recipe file: %s\n", path)
		return {}, false
	}
	defer delete(data, context.allocator)

	recipe := Recipe{
		ingredients = make([dynamic]RecipeIngredient),
	}

	content := string(data)
	lines := strings.split_lines(content)
	defer delete(lines)

	current_section := ""
	current_ingredient: RecipeIngredient

	for line in lines {
		trimmed := strings.trim_space(line)
		if len(trimmed) == 0 || trimmed[0] == '#' {
			continue
		}

		if strings.has_prefix(trimmed, "[[") && strings.has_suffix(trimmed, "]]") {
			if current_section == "ingredients" && current_ingredient.name != "" {
				append(&recipe.ingredients, current_ingredient)
			}
			current_section = strings.trim_space(trimmed[2:len(trimmed)-2])
			current_ingredient = {}
			continue
		}

		if strings.has_prefix(trimmed, "[") && strings.has_suffix(trimmed, "]") {
			if current_section == "ingredients" && current_ingredient.name != "" {
				append(&recipe.ingredients, current_ingredient)
			}
			current_section = strings.trim_space(trimmed[1:len(trimmed)-1])
			current_ingredient = {}
			continue
		}

		eq_idx := strings.index_byte(trimmed, '=')
		if eq_idx < 0 {
			continue
		}

		key := strings.trim_space(trimmed[:eq_idx])
		val_str := strings.trim_space(trimmed[eq_idx+1:])

		if current_section == "" {
			switch key {
			case "name":
				recipe.name = parse_string(val_str)
			case "servings":
				recipe.servings = u32(parse_int(val_str))
			case "instructions":
				recipe.instructions = parse_string(val_str)
			}
		} else if current_section == "ingredients" {
			switch key {
			case "name":
				current_ingredient.name = parse_string(val_str)
			case "amount":
				current_ingredient.amount = parse_float(val_str)
			case "unit":
				current_ingredient.unit = parse_string(val_str)
			}
		}
	}

	if current_section == "ingredients" && current_ingredient.name != "" {
		append(&recipe.ingredients, current_ingredient)
	}

	return recipe, true
}

load_ingredient :: proc(path: string) -> (Ingredient, bool) {
	data, err := os.read_entire_file_from_path(path, context.allocator)
	if err != nil {
		fmt.eprintf("Failed to read ingredient file: %s\n", path)
		return {}, false
	}
	defer delete(data, context.allocator)

	ingredient := Ingredient{
		conversions = make([dynamic]Conversion),
	}

	content := string(data)
	lines := strings.split_lines(content)
	defer delete(lines)

	current_section := ""
	current_conversion: Conversion

	for line in lines {
		trimmed := strings.trim_space(line)
		if len(trimmed) == 0 || trimmed[0] == '#' {
			continue
		}

		if strings.has_prefix(trimmed, "[[") && strings.has_suffix(trimmed, "]]") {
			if current_section == "conversions" && current_conversion.from_unit != "" {
				append(&ingredient.conversions, current_conversion)
			}
			current_section = strings.trim_space(trimmed[2:len(trimmed)-2])
			current_conversion = {}
			continue
		}

		if strings.has_prefix(trimmed, "[") && strings.has_suffix(trimmed, "]") {
			if current_section == "conversions" && current_conversion.from_unit != "" {
				append(&ingredient.conversions, current_conversion)
			}
			current_section = strings.trim_space(trimmed[1:len(trimmed)-1])
			current_conversion = {}
			continue
		}

		eq_idx := strings.index_byte(trimmed, '=')
		if eq_idx < 0 {
			continue
		}

		key := strings.trim_space(trimmed[:eq_idx])
		val_str := strings.trim_space(trimmed[eq_idx+1:])

		if current_section == "" {
			switch key {
			case "name":
				ingredient.name = parse_string(val_str)
			case "preferred_unit":
				ingredient.preferred_unit = parse_string(val_str)
			}
		} else if current_section == "conversions" {
			switch key {
			case "from_unit":
				current_conversion.from_unit = parse_string(val_str)
			case "to_unit":
				current_conversion.to_unit = parse_string(val_str)
			case "factor":
				current_conversion.factor = parse_float(val_str)
			}
		}
	}

	if current_section == "conversions" && current_conversion.from_unit != "" {
		append(&ingredient.conversions, current_conversion)
	}

	return ingredient, true
}

list_recipes :: proc(dir: string) -> [dynamic]struct{ name: string, recipe: Recipe } {
	result := make([dynamic]struct{ name: string, recipe: Recipe })

	fd, err := os.open(dir, os.O_RDONLY)
	if err != nil {
		return result
	}
	defer os.close(fd)

	files, read_err := os.read_directory(fd, -1, context.allocator)
	if read_err != nil {
		return result
	}
	defer delete(files, context.allocator)

	for fi in files {
		if fi.type == .Directory {
			continue
		}
		name := fi.name
		if !strings.has_suffix(name, ".toml") {
			continue
		}
		stem := name[:len(name)-5]
		path := fmt.tprintf("%s/%s", dir, name)
		recipe, ok := load_recipe(path)
		if ok {
			append(&result, struct{ name: string, recipe: Recipe }{ stem, recipe })
		} else {
			fmt.eprintf("Warning: failed to load recipe %s\n", path)
		}
	}

	// Sort by name
	for i := 0; i < len(result); i += 1 {
		for j := i + 1; j < len(result); j += 1 {
			if strings.compare(result[i].name, result[j].name) > 0 {
				tmp := result[i]
				result[i] = result[j]
				result[j] = tmp
			}
		}
	}

	return result
}

list_ingredients :: proc(dir: string) -> [dynamic]struct{ name: string, ingredient: Ingredient } {
	result := make([dynamic]struct{ name: string, ingredient: Ingredient })

	fd, err := os.open(dir, os.O_RDONLY)
	if err != nil {
		return result
	}
	defer os.close(fd)

	files, read_err := os.read_directory(fd, -1, context.allocator)
	if read_err != nil {
		return result
	}
	defer delete(files, context.allocator)

	for fi in files {
		if fi.type == .Directory {
			continue
		}
		name := fi.name
		if !strings.has_suffix(name, ".toml") {
			continue
		}
		stem := name[:len(name)-5]
		path := fmt.tprintf("%s/%s", dir, name)
		ing, ok := load_ingredient(path)
		if ok {
			append(&result, struct{ name: string, ingredient: Ingredient }{ stem, ing })
		} else {
			fmt.eprintf("Warning: failed to load ingredient %s\n", path)
		}
	}

	// Sort by name
	for i := 0; i < len(result); i += 1 {
		for j := i + 1; j < len(result); j += 1 {
			if strings.compare(result[i].name, result[j].name) > 0 {
				tmp := result[i]
				result[i] = result[j]
				result[j] = tmp
			}
		}
	}

	return result
}

parse_string :: proc(s: string) -> string {
	trimmed := strings.trim_space(s)
	result := trimmed
	if len(trimmed) >= 2 && trimmed[0] == '"' && trimmed[len(trimmed)-1] == '"' {
		result = trimmed[1:len(trimmed)-1]
	}
	return strings.clone(result, context.allocator)
}

parse_int :: proc(s: string) -> int {
	trimmed := strings.trim_space(s)
	val, _ := strconv.parse_int(trimmed)
	return val
}

parse_float :: proc(s: string) -> f64 {
	trimmed := strings.trim_space(s)
	val, _ := strconv.parse_f64(trimmed)
	return val
}
