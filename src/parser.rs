use crate::models::{Ingredient, Recipe};
use anyhow::{Context, Result};
use std::fs;
use std::path::Path;

pub fn load_recipe<P: AsRef<Path>>(path: P) -> Result<Recipe> {
    let content = fs::read_to_string(&path)
        .with_context(|| format!("Failed to read recipe file: {:?}", path.as_ref()))?;
    let recipe: Recipe = toml::from_str(&content)
        .with_context(|| format!("Failed to parse recipe file: {:?}", path.as_ref()))?;
    Ok(recipe)
}

pub fn load_ingredient<P: AsRef<Path>>(path: P) -> Result<Ingredient> {
    let content = fs::read_to_string(&path)
        .with_context(|| format!("Failed to read ingredient file: {:?}", path.as_ref()))?;
    let ingredient: Ingredient = toml::from_str(&content)
        .with_context(|| format!("Failed to parse ingredient file: {:?}", path.as_ref()))?;
    Ok(ingredient)
}

pub fn list_recipes<P: AsRef<Path>>(dir: P) -> Result<Vec<(String, Recipe)>> {
    let mut recipes = Vec::new();
    let dir = dir.as_ref();

    if !dir.exists() {
        return Ok(recipes);
    }

    for entry in fs::read_dir(dir)? {
        let entry = entry?;
        let path = entry.path();
        if path.extension().and_then(|s| s.to_str()) == Some("toml") {
            match load_recipe(&path) {
                Ok(recipe) => {
                    let name = path
                        .file_stem()
                        .and_then(|s| s.to_str())
                        .unwrap_or("unknown")
                        .to_string();
                    recipes.push((name, recipe));
                }
                Err(e) => {
                    eprintln!("Warning: failed to load recipe {:?}: {}", path, e);
                }
            }
        }
    }

    recipes.sort_by(|a, b| a.0.cmp(&b.0));
    Ok(recipes)
}

pub fn list_ingredients<P: AsRef<Path>>(dir: P) -> Result<Vec<(String, Ingredient)>> {
    let mut ingredients = Vec::new();
    let dir = dir.as_ref();

    if !dir.exists() {
        return Ok(ingredients);
    }

    for entry in fs::read_dir(dir)? {
        let entry = entry?;
        let path = entry.path();
        if path.extension().and_then(|s| s.to_str()) == Some("toml") {
            match load_ingredient(&path) {
                Ok(ingredient) => {
                    let name = path
                        .file_stem()
                        .and_then(|s| s.to_str())
                        .unwrap_or("unknown")
                        .to_string();
                    ingredients.push((name, ingredient));
                }
                Err(e) => {
                    eprintln!("Warning: failed to load ingredient {:?}: {}", path, e);
                }
            }
        }
    }

    ingredients.sort_by(|a, b| a.0.cmp(&b.0));
    Ok(ingredients)
}
