use serde::{Deserialize, Serialize};
use std::collections::HashMap;

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct Recipe {
    pub name: String,
    pub servings: u32,
    pub ingredients: Vec<RecipeIngredient>,
    pub instructions: String,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct RecipeIngredient {
    pub name: String,
    pub amount: f64,
    pub unit: String,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct Ingredient {
    pub name: String,
    pub preferred_unit: String,
    #[serde(default)]
    pub conversions: Vec<Conversion>,
}

#[derive(Debug, Clone, Deserialize, Serialize)]
pub struct Conversion {
    pub from_unit: String,
    pub to_unit: String,
    pub factor: f64,
}

#[derive(Debug, Clone)]
pub struct SelectedRecipe {
    pub recipe: Recipe,
    pub instances: u32,
    pub servings: u32,
}

impl SelectedRecipe {
    pub fn total_servings(&self) -> f64 {
        self.instances as f64 * self.servings as f64
    }

    pub fn scaled_ingredients(&self) -> Vec<RecipeIngredient> {
        let scale = self.total_servings() / self.recipe.servings as f64;
        self.recipe
            .ingredients
            .iter()
            .map(|ing| RecipeIngredient {
                name: ing.name.clone(),
                amount: ing.amount * scale,
                unit: ing.unit.clone(),
            })
            .collect()
    }
}

#[derive(Debug, Clone)]
pub struct ShoppingIngredient {
    pub name: String,
    pub amount: f64,
    pub unit: String,
    pub sources: Vec<String>,
}

pub struct UnitConverter {
    base_units: HashMap<String, HashMap<String, f64>>,
}

impl UnitConverter {
    pub fn new() -> Self {
        let mut base_units = HashMap::new();

        let mut mass = HashMap::new();
        mass.insert("g".to_string(), 1.0);
        mass.insert("kg".to_string(), 1000.0);
        mass.insert("mg".to_string(), 0.001);
        base_units.insert("mass".to_string(), mass);

        let mut volume = HashMap::new();
        volume.insert("ml".to_string(), 1.0);
        volume.insert("l".to_string(), 1000.0);
        volume.insert("dl".to_string(), 100.0);
        volume.insert("cl".to_string(), 10.0);
        volume.insert("cups".to_string(), 240.0);
        base_units.insert("volume".to_string(), volume);

        let mut count = HashMap::new();
        count.insert("pcs".to_string(), 1.0);
        count.insert("pinch".to_string(), 1.0);
        base_units.insert("count".to_string(), count);

        Self { base_units }
    }

    fn get_unit_type(unit: &str) -> Option<String> {
        let unit = unit.to_lowercase();
        match unit.as_str() {
            "g" | "kg" | "mg" => Some("mass".to_string()),
            "ml" | "l" | "dl" | "cl" | "cups" => Some("volume".to_string()),
            "pcs" | "pinch" => Some("count".to_string()),
            "to_taste" => Some("special".to_string()),
            _ => None,
        }
    }

    pub fn can_convert_directly(from: &str, to: &str) -> bool {
        Self::get_unit_type(from) == Self::get_unit_type(to)
            && Self::get_unit_type(from) != Some("special".to_string())
    }

    pub fn convert_base(&self, amount: f64, from: &str) -> Option<(f64, String)> {
        let unit_type = Self::get_unit_type(from)?;
        if unit_type == "special" {
            return Some((amount, from.to_string()));
        }
        let units = self.base_units.get(&unit_type)?;
        let factor = units.get(&from.to_lowercase())?;
        Some((amount * factor, unit_type))
    }

    pub fn convert_from_base(&self, amount: f64, to: &str) -> Option<f64> {
        let unit_type = Self::get_unit_type(to)?;
        if unit_type == "special" {
            return Some(amount);
        }
        let units = self.base_units.get(&unit_type)?;
        let factor = units.get(&to.to_lowercase())?;
        Some(amount / factor)
    }

    pub fn convert_with_ingredient(
        &self,
        amount: f64,
        from: &str,
        to: &str,
        ingredient: &Ingredient,
    ) -> Option<f64> {
        if from.to_lowercase() == to.to_lowercase() {
            return Some(amount);
        }

        if Self::can_convert_directly(from, to) {
            let (base_amount, _) = self.convert_base(amount, from)?;
            return self.convert_from_base(base_amount, to);
        }

        for conv in &ingredient.conversions {
            if conv.from_unit.to_lowercase() == from.to_lowercase()
                && conv.to_unit.to_lowercase() == to.to_lowercase()
            {
                return Some(amount * conv.factor);
            }
            if conv.from_unit.to_lowercase() == to.to_lowercase()
                && conv.to_unit.to_lowercase() == from.to_lowercase()
            {
                return Some(amount / conv.factor);
            }
        }

        let (from_base, from_type) = self.convert_base(amount, from)?;

        for conv in &ingredient.conversions {
            let conv_from_type = Self::get_unit_type(&conv.from_unit)?;
            let conv_to_type = Self::get_unit_type(&conv.to_unit)?;

            if conv_from_type == from_type && conv_to_type == Self::get_unit_type(to)? {
                let converted = from_base * conv.factor;
                if let Some(result) = self.convert_from_base(converted, to) {
                    return Some(result);
                }
            }
            if conv_to_type == from_type && conv_from_type == Self::get_unit_type(to)? {
                let converted = from_base / conv.factor;
                if let Some(result) = self.convert_from_base(converted, to) {
                    return Some(result);
                }
            }
        }

        None
    }

    pub fn convert_to_preferred(
        &self,
        amount: f64,
        from: &str,
        ingredient: &Ingredient,
    ) -> Option<(f64, String)> {
        let to = &ingredient.preferred_unit;
        if let Some(converted) = self.convert_with_ingredient(amount, from, to, ingredient) {
            return Some((converted, to.clone()));
        }
        Some((amount, from.to_string()))
    }
}

impl Default for UnitConverter {
    fn default() -> Self {
        Self::new()
    }
}
