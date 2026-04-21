use crate::models::{Ingredient, Recipe, SelectedRecipe, ShoppingIngredient, UnitConverter};
use crate::parser::{list_ingredients, list_recipes};
use anyhow::Result;
use crossterm::event::{KeyCode, KeyEvent, KeyModifiers};
use std::collections::HashMap;
use std::path::PathBuf;

#[derive(Debug, Clone, PartialEq)]
pub enum AppStage {
    RecipeSelection,
    IngredientEdit,
    Done,
}

#[derive(Debug, Clone, PartialEq)]
pub enum Pane {
    Left,
    Right,
}

#[derive(Debug, Clone)]
pub struct PopupState {
    pub instances: u32,
    pub servings: u32,
    pub selected_field: usize,
    pub recipe_name: String,
}

impl PopupState {
    pub fn new(recipe_name: String) -> Self {
        Self {
            instances: 1,
            servings: 1,
            selected_field: 0,
            recipe_name,
        }
    }
}

#[derive(Debug, Clone)]
pub struct IngredientPopupState {
    pub amount: f64,
    pub unit: String,
    pub ingredient_name: String,
    pub is_editing: bool,
}

impl IngredientPopupState {
    pub fn new(
        ingredient_name: String,
        current_amount: f64,
        current_unit: String,
        is_editing: bool,
    ) -> Self {
        Self {
            amount: current_amount,
            unit: current_unit,
            ingredient_name,
            is_editing,
        }
    }
}

pub struct App {
    pub stage: AppStage,
    pub pane: Pane,
    pub recipes: Vec<(String, Recipe)>,
    pub selected_recipes: Vec<SelectedRecipe>,
    pub recipe_cursor: usize,
    pub selected_recipe_cursor: usize,
    pub ingredients: Vec<(String, Ingredient)>,
    pub shopping_ingredients: Vec<ShoppingIngredient>,
    pub ingredient_cursor: usize,
    pub shopping_ingredient_cursor: usize,
    pub popup: Option<PopupState>,
    pub ingredient_popup: Option<IngredientPopupState>,
    pub converter: UnitConverter,
    #[allow(dead_code)]
    pub _recipes_dir: PathBuf,
    #[allow(dead_code)]
    pub _ingredients_dir: PathBuf,
    pub should_quit: bool,
    pub output_file: PathBuf,
}

impl App {
    pub fn new() -> Result<Self> {
        let recipes_dir = PathBuf::from("recipes");
        let ingredients_dir = PathBuf::from("ingredients");

        let recipes = list_recipes(&recipes_dir)?;
        let ingredients = list_ingredients(&ingredients_dir)?;

        Ok(Self {
            stage: AppStage::RecipeSelection,
            pane: Pane::Left,
            recipes,
            selected_recipes: Vec::new(),
            recipe_cursor: 0,
            selected_recipe_cursor: 0,
            ingredients,
            shopping_ingredients: Vec::new(),
            ingredient_cursor: 0,
            shopping_ingredient_cursor: 0,
            popup: None,
            ingredient_popup: None,
            converter: UnitConverter::new(),
            _recipes_dir: recipes_dir,
            _ingredients_dir: ingredients_dir,
            should_quit: false,
            output_file: PathBuf::from("shopping_list.md"),
        })
    }

    pub fn on_key(&mut self, key: KeyEvent) {
        if self.popup.is_some() {
            self.handle_popup_key(key);
            return;
        }

        if self.ingredient_popup.is_some() {
            self.handle_ingredient_popup_key(key);
            return;
        }

        match key.code {
            KeyCode::Char('q') if key.modifiers.is_empty() => {
                self.should_quit = true;
            }
            KeyCode::Char('n') if key.modifiers.contains(KeyModifiers::CONTROL) => {
                self.next_stage();
            }
            KeyCode::Tab => {
                self.toggle_pane();
            }
            KeyCode::BackTab => {
                self.toggle_pane();
            }
            KeyCode::Up => {
                self.move_cursor_up();
            }
            KeyCode::Down => {
                self.move_cursor_down();
            }
            KeyCode::Enter => {
                self.handle_enter();
            }
            KeyCode::Delete | KeyCode::Backspace => {
                self.handle_delete();
            }
            _ => {}
        }
    }

    fn toggle_pane(&mut self) {
        self.pane = match self.pane {
            Pane::Left => Pane::Right,
            Pane::Right => Pane::Left,
        };
    }

    fn move_cursor_up(&mut self) {
        match self.stage {
            AppStage::RecipeSelection => match self.pane {
                Pane::Left => {
                    if self.recipe_cursor > 0 {
                        self.recipe_cursor -= 1;
                    }
                }
                Pane::Right => {
                    if self.selected_recipe_cursor > 0 {
                        self.selected_recipe_cursor -= 1;
                    }
                }
            },
            AppStage::IngredientEdit => match self.pane {
                Pane::Left => {
                    if self.shopping_ingredient_cursor > 0 {
                        self.shopping_ingredient_cursor -= 1;
                    }
                }
                Pane::Right => {
                    if self.ingredient_cursor > 0 {
                        self.ingredient_cursor -= 1;
                    }
                }
            },
            _ => {}
        }
    }

    fn move_cursor_down(&mut self) {
        match self.stage {
            AppStage::RecipeSelection => match self.pane {
                Pane::Left => {
                    if self.recipe_cursor + 1 < self.recipes.len() {
                        self.recipe_cursor += 1;
                    }
                }
                Pane::Right => {
                    if self.selected_recipe_cursor + 1 < self.selected_recipes.len() {
                        self.selected_recipe_cursor += 1;
                    }
                }
            },
            AppStage::IngredientEdit => match self.pane {
                Pane::Left => {
                    if self.shopping_ingredient_cursor + 1 < self.shopping_ingredients.len() {
                        self.shopping_ingredient_cursor += 1;
                    }
                }
                Pane::Right => {
                    if self.ingredient_cursor + 1 < self.ingredients.len() {
                        self.ingredient_cursor += 1;
                    }
                }
            },
            _ => {}
        }
    }

    fn handle_enter(&mut self) {
        match self.stage {
            AppStage::RecipeSelection => match self.pane {
                Pane::Left => {
                    if let Some((name, _)) = self.recipes.get(self.recipe_cursor) {
                        self.popup = Some(PopupState::new(name.clone()));
                    }
                }
                Pane::Right => {
                    if let Some(selected) = self.selected_recipes.get(self.selected_recipe_cursor) {
                        let recipe_name = selected.recipe.name.clone();
                        self.popup = Some(PopupState::new(recipe_name));
                    }
                }
            },
            AppStage::IngredientEdit => match self.pane {
                Pane::Left => {
                    if let Some(ing) = self
                        .shopping_ingredients
                        .get(self.shopping_ingredient_cursor)
                    {
                        self.ingredient_popup = Some(IngredientPopupState::new(
                            ing.name.clone(),
                            ing.amount,
                            ing.unit.clone(),
                            true,
                        ));
                    }
                }
                Pane::Right => {
                    if let Some((name, ingredient)) = self.ingredients.get(self.ingredient_cursor) {
                        if let Some(existing) =
                            self.shopping_ingredients.iter().find(|i| i.name == *name)
                        {
                            self.ingredient_popup = Some(IngredientPopupState::new(
                                name.clone(),
                                existing.amount,
                                existing.unit.clone(),
                                true,
                            ));
                        } else {
                            self.ingredient_popup = Some(IngredientPopupState::new(
                                name.clone(),
                                1.0,
                                ingredient.preferred_unit.clone(),
                                false,
                            ));
                        }
                    }
                }
            },
            _ => {}
        }
    }

    fn handle_delete(&mut self) {
        match self.stage {
            AppStage::RecipeSelection => {
                if self.pane == Pane::Right
                    && self.selected_recipe_cursor < self.selected_recipes.len()
                {
                    self.selected_recipes.remove(self.selected_recipe_cursor);
                    if self.selected_recipe_cursor > 0
                        && self.selected_recipe_cursor >= self.selected_recipes.len()
                    {
                        self.selected_recipe_cursor -= 1;
                    }
                }
            }
            AppStage::IngredientEdit => {
                if self.pane == Pane::Left
                    && self.shopping_ingredient_cursor < self.shopping_ingredients.len()
                {
                    self.shopping_ingredients
                        .remove(self.shopping_ingredient_cursor);
                    if self.shopping_ingredient_cursor > 0
                        && self.shopping_ingredient_cursor >= self.shopping_ingredients.len()
                    {
                        self.shopping_ingredient_cursor -= 1;
                    }
                }
            }
            _ => {}
        }
    }

    fn handle_popup_key(&mut self, key: KeyEvent) {
        let mut close_popup = false;
        let mut save = false;

        if let Some(ref mut popup) = self.popup {
            match key.code {
                KeyCode::Esc => {
                    close_popup = true;
                }
                KeyCode::Enter => {
                    close_popup = true;
                    save = true;
                }
                KeyCode::Tab => {
                    popup.selected_field = (popup.selected_field + 1) % 2;
                }
                KeyCode::Up => match popup.selected_field {
                    0 => popup.instances = popup.instances.saturating_add(1),
                    1 => popup.servings = popup.servings.saturating_add(1),
                    _ => {}
                },
                KeyCode::Down => match popup.selected_field {
                    0 => popup.instances = popup.instances.saturating_sub(1).max(1),
                    1 => popup.servings = popup.servings.saturating_sub(1).max(1),
                    _ => {}
                },
                KeyCode::Right => match popup.selected_field {
                    0 => popup.instances = popup.instances.saturating_add(1),
                    1 => popup.servings = popup.servings.saturating_add(1),
                    _ => {}
                },
                KeyCode::Left => match popup.selected_field {
                    0 => popup.instances = popup.instances.saturating_sub(1).max(1),
                    1 => popup.servings = popup.servings.saturating_sub(1).max(1),
                    _ => {}
                },
                _ => {}
            }
        }

        if close_popup {
            if let Some(popup) = self.popup.take() {
                if save {
                    if let Some((_, recipe)) =
                        self.recipes.iter().find(|(n, _)| n == &popup.recipe_name)
                    {
                        let selected = SelectedRecipe {
                            recipe: recipe.clone(),
                            instances: popup.instances,
                            servings: popup.servings,
                        };

                        if let Some(pos) = self
                            .selected_recipes
                            .iter()
                            .position(|s| s.recipe.name == popup.recipe_name)
                        {
                            self.selected_recipes[pos] = selected;
                        } else {
                            self.selected_recipes.push(selected);
                        }
                    }
                }
            }
        }
    }

    fn handle_ingredient_popup_key(&mut self, key: KeyEvent) {
        let mut close_popup = false;
        let mut save = false;

        if let Some(ref mut popup) = self.ingredient_popup {
            match key.code {
                KeyCode::Esc => {
                    close_popup = true;
                }
                KeyCode::Enter => {
                    close_popup = true;
                    save = true;
                }
                KeyCode::Up | KeyCode::Right => {
                    popup.amount += 1.0;
                }
                KeyCode::Down | KeyCode::Left => {
                    popup.amount = (popup.amount - 1.0).max(0.0);
                }
                KeyCode::Char(c) if c.is_numeric() => {
                    popup.amount = popup.amount * 10.0 + c.to_digit(10).unwrap() as f64;
                }
                KeyCode::Backspace => {
                    popup.amount = (popup.amount / 10.0).floor();
                }
                _ => {}
            }
        }

        if close_popup {
            if let Some(popup) = self.ingredient_popup.take() {
                if save && popup.amount > 0.0 {
                    if let Some(pos) = self
                        .shopping_ingredients
                        .iter()
                        .position(|i| i.name == popup.ingredient_name)
                    {
                        self.shopping_ingredients[pos].amount = popup.amount;
                        self.shopping_ingredients[pos].unit = popup.unit;
                    } else {
                        self.shopping_ingredients.push(ShoppingIngredient {
                            name: popup.ingredient_name,
                            amount: popup.amount,
                            unit: popup.unit,
                            sources: vec!["Manual".to_string()],
                        });
                    }
                }
            }
        }
    }

    fn next_stage(&mut self) {
        match self.stage {
            AppStage::RecipeSelection => {
                self.generate_shopping_list();
                self.stage = AppStage::IngredientEdit;
                self.pane = Pane::Left;
                self.ingredient_cursor = 0;
                self.shopping_ingredient_cursor = 0;
            }
            AppStage::IngredientEdit => {
                if let Err(e) = self.save_shopping_list() {
                    eprintln!("Failed to save shopping list: {}", e);
                }
                self.stage = AppStage::Done;
            }
            AppStage::Done => {}
        }
    }

    fn generate_shopping_list(&mut self) {
        let mut ingredient_map: HashMap<String, (f64, String, Vec<String>)> = HashMap::new();

        for selected in &self.selected_recipes {
            let scaled = selected.scaled_ingredients();
            for ing in scaled {
                let entry = ingredient_map.entry(ing.name.clone()).or_insert((
                    0.0,
                    ing.unit.clone(),
                    Vec::new(),
                ));

                if let Some((_, ingredient)) = self
                    .ingredients
                    .iter()
                    .find(|(n, _)| n.to_lowercase() == ing.name.to_lowercase())
                {
                    if let Some((converted_amount, converted_unit)) = self
                        .converter
                        .convert_to_preferred(ing.amount, &ing.unit, ingredient)
                    {
                        entry.0 += converted_amount;
                        entry.1 = converted_unit;
                    } else {
                        entry.0 += ing.amount;
                        entry.1 = ing.unit.clone();
                    }
                } else {
                    entry.0 += ing.amount;
                    entry.1 = ing.unit.clone();
                }

                let source = format!(
                    "{} ({} servings)",
                    selected.recipe.name,
                    selected.total_servings()
                );
                if !entry.2.contains(&source) {
                    entry.2.push(source);
                }
            }
        }

        self.shopping_ingredients = ingredient_map
            .into_iter()
            .map(|(name, (amount, unit, sources))| ShoppingIngredient {
                name,
                amount,
                unit,
                sources,
            })
            .collect();

        self.shopping_ingredients
            .sort_by(|a, b| a.name.cmp(&b.name));
    }

    fn save_shopping_list(&self) -> Result<()> {
        use std::fs::File;
        use std::io::Write;

        let mut file = File::create(&self.output_file)?;

        writeln!(file, "# Shopping List\n")?;
        writeln!(file, "Generated from recipes:\n")?;

        for selected in &self.selected_recipes {
            writeln!(
                file,
                "- {} ({} instances, {} servings total)",
                selected.recipe.name,
                selected.instances,
                selected.total_servings()
            )?;
        }

        writeln!(file, "\n## Ingredients\n")?;

        for ing in &self.shopping_ingredients {
            writeln!(file, "- {:.2} {} {}", ing.amount, ing.unit, ing.name)?;
        }

        writeln!(file, "\n---\n")?;
        writeln!(file, "### Sources\n")?;

        for ing in &self.shopping_ingredients {
            if !ing.sources.is_empty() {
                writeln!(file, "**{}**: {}", ing.name, ing.sources.join(", "))?;
            }
        }

        Ok(())
    }
}
