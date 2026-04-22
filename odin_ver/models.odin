package main

Recipe :: struct {
	name:         string,
	servings:     u32,
	ingredients:  [dynamic]RecipeIngredient,
	instructions: string,
}

RecipeIngredient :: struct {
	name:   string,
	amount: f64,
	unit:   string,
}

Ingredient :: struct {
	name:            string,
	preferred_unit:  string,
	conversions:     [dynamic]Conversion,
}

Conversion :: struct {
	from_unit: string,
	to_unit:   string,
	factor:    f64,
}

SelectedRecipe :: struct {
	recipe:    Recipe,
	instances: u32,
	servings:  u32,
}

total_servings :: proc(sr: ^SelectedRecipe) -> f64 {
	return f64(sr.instances) * f64(sr.servings)
}

scaled_ingredients :: proc(sr: ^SelectedRecipe, allocator := context.allocator) -> [dynamic]RecipeIngredient {
	scale := total_servings(sr) / f64(sr.recipe.servings)
	result := make([dynamic]RecipeIngredient, allocator)
	for ing in sr.recipe.ingredients {
		append(&result, RecipeIngredient{
			name   = ing.name,
			amount = ing.amount * scale,
			unit   = ing.unit,
		})
	}
	return result
}

ShoppingIngredient :: struct {
	name:    string,
	amount:  f64,
	unit:    string,
	sources: [dynamic]string,
}

UnitConverter :: struct {
	base_units: map[string]map[string]f64,
}

init_converter :: proc() -> UnitConverter {
	uc: UnitConverter
	uc.base_units = make(map[string]map[string]f64)

	mass := make(map[string]f64)
	mass["g"] = 1.0
	mass["kg"] = 1000.0
	mass["mg"] = 0.001
	uc.base_units["mass"] = mass

	volume := make(map[string]f64)
	volume["ml"] = 1.0
	volume["l"] = 1000.0
	volume["dl"] = 100.0
	volume["cl"] = 10.0
	volume["cups"] = 240.0
	uc.base_units["volume"] = volume

	count := make(map[string]f64)
	count["pcs"] = 1.0
	count["pinch"] = 1.0
	uc.base_units["count"] = count

	return uc
}

destroy_converter :: proc(uc: ^UnitConverter) {
	for _, v in uc.base_units {
		delete(v)
	}
	delete(uc.base_units)
}

get_unit_type :: proc(unit: string) -> (string, bool) {
	u := strings.to_lower(unit, context.temp_allocator)
	switch u {
	case "g", "kg", "mg":
		return "mass", true
	case "ml", "l", "dl", "cl", "cups":
		return "volume", true
	case "pcs", "pinch":
		return "count", true
	case "to_taste":
		return "special", true
	}
	return "", false
}

can_convert_directly :: proc(from, to: string) -> bool {
	ft, fok := get_unit_type(from)
	ftt, tok := get_unit_type(to)
	return fok && tok && ft == ftt && ft != "special"
}

convert_base :: proc(uc: ^UnitConverter, amount: f64, from: string) -> (f64, string, bool) {
	utype, ok := get_unit_type(from)
	if !ok {
		return 0, "", false
	}
	if utype == "special" {
		return amount, from, true
	}
	units, ok2 := uc.base_units[utype]
	if !ok2 {
		return 0, "", false
	}
	factor, ok3 := units[strings.to_lower(from, context.temp_allocator)]
	if !ok3 {
		return 0, "", false
	}
	return amount * factor, utype, true
}

convert_from_base :: proc(uc: ^UnitConverter, amount: f64, to: string) -> (f64, bool) {
	utype, ok := get_unit_type(to)
	if !ok {
		return 0, false
	}
	if utype == "special" {
		return amount, true
	}
	units, ok2 := uc.base_units[utype]
	if !ok2 {
		return 0, false
	}
	factor, ok3 := units[strings.to_lower(to, context.temp_allocator)]
	if !ok3 {
		return 0, false
	}
	return amount / factor, true
}

convert_with_ingredient :: proc(
	uc: ^UnitConverter,
	amount: f64,
	from: string,
	to: string,
	ingredient: ^Ingredient,
) -> (f64, bool) {
	if strings.to_lower(from, context.temp_allocator) == strings.to_lower(to, context.temp_allocator) {
		return amount, true
	}

	if can_convert_directly(from, to) {
		base_amount, _, ok := convert_base(uc, amount, from)
		if ok {
			return convert_from_base(uc, base_amount, to)
		}
		return 0, false
	}

	for conv in ingredient.conversions {
		if strings.to_lower(conv.from_unit, context.temp_allocator) == strings.to_lower(from, context.temp_allocator) &&
		   strings.to_lower(conv.to_unit, context.temp_allocator) == strings.to_lower(to, context.temp_allocator) {
			return amount * conv.factor, true
		}
		if strings.to_lower(conv.from_unit, context.temp_allocator) == strings.to_lower(to, context.temp_allocator) &&
		   strings.to_lower(conv.to_unit, context.temp_allocator) == strings.to_lower(from, context.temp_allocator) {
			return amount / conv.factor, true
		}
	}

	from_base, from_type, ok := convert_base(uc, amount, from)
	if !ok {
		return 0, false
	}

	to_type, tok := get_unit_type(to)
	if !tok {
		return 0, false
	}

	for conv in ingredient.conversions {
		conv_from_type, cfok := get_unit_type(conv.from_unit)
		conv_to_type, ctok := get_unit_type(conv.to_unit)
		if !cfok || !ctok {
			continue
		}

		if conv_from_type == from_type && conv_to_type == to_type {
			converted := from_base * conv.factor
			res, rok := convert_from_base(uc, converted, to)
			if rok {
				return res, true
			}
		}
		if conv_to_type == from_type && conv_from_type == to_type {
			converted := from_base / conv.factor
			res, rok := convert_from_base(uc, converted, to)
			if rok {
				return res, true
			}
		}
	}

	return 0, false
}

convert_to_preferred :: proc(
	uc: ^UnitConverter,
	amount: f64,
	from: string,
	ingredient: ^Ingredient,
) -> (f64, string) {
	to := ingredient.preferred_unit
	converted, ok := convert_with_ingredient(uc, amount, from, to, ingredient)
	if ok {
		return converted, to
	}
	return amount, from
}

import "core:strings"
