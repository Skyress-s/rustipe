use ratatui::{
    layout::{Alignment, Constraint, Direction, Layout, Rect},
    style::{Color, Style},
    widgets::{Block, Borders, Clear, List, ListItem, Paragraph, Wrap},
    Frame,
};

use crate::app::{App, AppStage, Pane, PopupState};

pub fn draw(f: &mut Frame, app: &App) {
    match app.stage {
        AppStage::RecipeSelection => draw_recipe_selection(f, app),
        AppStage::IngredientEdit => draw_ingredient_edit(f, app),
        AppStage::Done => draw_done(f, app),
    }

    if let Some(ref popup) = app.popup {
        draw_popup(f, popup);
    }

    if let Some(ref popup) = app.ingredient_popup {
        draw_ingredient_popup(f, popup);
    }
}

fn draw_recipe_selection(f: &mut Frame, app: &App) {
    let chunks = Layout::default()
        .direction(Direction::Horizontal)
        .constraints([Constraint::Percentage(50), Constraint::Percentage(50)])
        .split(f.area());

    let recipes_style = if app.pane == Pane::Left {
        Style::default().fg(Color::Yellow)
    } else {
        Style::default()
    };

    let selected_style = if app.pane == Pane::Right {
        Style::default().fg(Color::Yellow)
    } else {
        Style::default()
    };

    let recipes_block = Block::default()
        .title("Recipes")
        .borders(Borders::ALL)
        .border_style(recipes_style);

    let recipe_items: Vec<ListItem> = app
        .recipes
        .iter()
        .enumerate()
        .map(|(i, (name, recipe))| {
            let style = if i == app.recipe_cursor {
                Style::default().fg(Color::Black).bg(Color::White)
            } else {
                Style::default()
            };
            ListItem::new(format!("{} ({} servings)", name, recipe.servings)).style(style)
        })
        .collect();

    let recipes_list = List::new(recipe_items).block(recipes_block);
    f.render_widget(recipes_list, chunks[0]);

    let selected_block = Block::default()
        .title("Selected Recipes")
        .borders(Borders::ALL)
        .border_style(selected_style);

    let selected_items: Vec<ListItem> = app
        .selected_recipes
        .iter()
        .enumerate()
        .map(|(i, selected)| {
            let style = if i == app.selected_recipe_cursor {
                Style::default().fg(Color::Black).bg(Color::White)
            } else {
                Style::default()
            };
            ListItem::new(format!(
                "{} ({}x, {} servings)",
                selected.recipe.name,
                selected.instances,
                selected.total_servings()
            ))
            .style(style)
        })
        .collect();

    let selected_list = List::new(selected_items).block(selected_block);
    f.render_widget(selected_list, chunks[1]);

    draw_help(
        f,
        "Enter: Add/Edit | Tab: Switch | Del: Remove | Ctrl+N: Next | Q: Quit",
    );
}

fn draw_ingredient_edit(f: &mut Frame, app: &App) {
    let chunks = Layout::default()
        .direction(Direction::Horizontal)
        .constraints([Constraint::Percentage(50), Constraint::Percentage(50)])
        .split(f.area());

    let shopping_style = if app.pane == Pane::Left {
        Style::default().fg(Color::Yellow)
    } else {
        Style::default()
    };

    let ingredients_style = if app.pane == Pane::Right {
        Style::default().fg(Color::Yellow)
    } else {
        Style::default()
    };

    let shopping_block = Block::default()
        .title("Shopping List Ingredients")
        .borders(Borders::ALL)
        .border_style(shopping_style);

    let shopping_items: Vec<ListItem> = app
        .shopping_ingredients
        .iter()
        .enumerate()
        .map(|(i, ing)| {
            let style = if i == app.shopping_ingredient_cursor {
                Style::default().fg(Color::Black).bg(Color::White)
            } else {
                Style::default()
            };
            ListItem::new(format!("{:.2} {} {}", ing.amount, ing.unit, ing.name)).style(style)
        })
        .collect();

    let shopping_list = List::new(shopping_items).block(shopping_block);
    f.render_widget(shopping_list, chunks[0]);

    let ingredients_block = Block::default()
        .title("Available Ingredients")
        .borders(Borders::ALL)
        .border_style(ingredients_style);

    let ingredient_items: Vec<ListItem> = app
        .ingredients
        .iter()
        .enumerate()
        .map(|(i, (name, ing))| {
            let style = if i == app.ingredient_cursor {
                Style::default().fg(Color::Black).bg(Color::White)
            } else {
                Style::default()
            };
            ListItem::new(format!("{} (preferred: {})", name, ing.preferred_unit)).style(style)
        })
        .collect();

    let ingredients_list = List::new(ingredient_items).block(ingredients_block);
    f.render_widget(ingredients_list, chunks[1]);

    draw_help(
        f,
        "Enter: Edit/Add | Tab: Switch | Del: Remove | Ctrl+N: Generate | Q: Quit",
    );
}

fn draw_done(f: &mut Frame, app: &App) {
    let text = format!(
        "Shopping list saved to: {}\n\nPress 'q' to quit.",
        app.output_file.display()
    );
    let paragraph = Paragraph::new(text)
        .alignment(Alignment::Center)
        .wrap(Wrap { trim: true });
    f.render_widget(paragraph, f.area());
}

fn draw_popup(f: &mut Frame, popup: &PopupState) {
    let area = f.area();
    let popup_area = centered_rect(40, 30, area);

    f.render_widget(Clear, popup_area);

    let block = Block::default()
        .title("Recipe Selection")
        .borders(Borders::ALL);

    let inner = block.inner(popup_area);
    f.render_widget(block, popup_area);

    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([
            Constraint::Length(3),
            Constraint::Length(3),
            Constraint::Min(0),
        ])
        .split(inner);

    let instances_style = if popup.selected_field == 0 {
        Style::default().fg(Color::Black).bg(Color::White)
    } else {
        Style::default()
    };

    let servings_style = if popup.selected_field == 1 {
        Style::default().fg(Color::Black).bg(Color::White)
    } else {
        Style::default()
    };

    let instances_text = format!("Instances: {}", popup.instances);
    let instances_para = Paragraph::new(instances_text).style(instances_style);
    f.render_widget(instances_para, chunks[0]);

    let servings_text = format!("Servings: {}", popup.servings);
    let servings_para = Paragraph::new(servings_text).style(servings_style);
    f.render_widget(servings_para, chunks[1]);

    let help_text = "↑↓/←→: Adjust | Tab: Switch field | Enter: Confirm | Esc: Cancel";
    let help_para = Paragraph::new(help_text).style(Style::default().fg(Color::Gray));
    f.render_widget(help_para, chunks[2]);
}

fn draw_ingredient_popup(f: &mut Frame, popup: &crate::app::IngredientPopupState) {
    let area = f.area();
    let popup_area = centered_rect(40, 15, area);

    f.render_widget(Clear, popup_area);

    let title = if popup.is_editing {
        "Edit Ingredient"
    } else {
        "Add Ingredient"
    };

    let block = Block::default().title(title).borders(Borders::ALL);

    let inner = block.inner(popup_area);
    f.render_widget(block, popup_area);

    let chunks = Layout::default()
        .direction(Direction::Vertical)
        .constraints([Constraint::Length(3), Constraint::Min(0)])
        .split(inner);

    let amount_style = Style::default().fg(Color::Black).bg(Color::White);

    let amount_text = format!("Amount: {:.2} {}", popup.amount, popup.unit);
    let amount_para = Paragraph::new(amount_text).style(amount_style);
    f.render_widget(amount_para, chunks[0]);

    let help_text = "↑↓/←→: Adjust | Enter: Confirm | Esc: Cancel";
    let help_para = Paragraph::new(help_text).style(Style::default().fg(Color::Gray));
    f.render_widget(help_para, chunks[1]);
}

fn draw_help(f: &mut Frame, text: &str) {
    let help_area = Rect {
        x: 0,
        y: f.area().height.saturating_sub(1),
        width: f.area().width,
        height: 1,
    };
    let help = Paragraph::new(text).style(Style::default().fg(Color::Gray));
    f.render_widget(help, help_area);
}

fn centered_rect(percent_x: u16, percent_y: u16, r: Rect) -> Rect {
    let popup_layout = Layout::default()
        .direction(Direction::Vertical)
        .constraints([
            Constraint::Percentage((100 - percent_y) / 2),
            Constraint::Percentage(percent_y),
            Constraint::Percentage((100 - percent_y) / 2),
        ])
        .split(r);

    Layout::default()
        .direction(Direction::Horizontal)
        .constraints([
            Constraint::Percentage((100 - percent_x) / 2),
            Constraint::Percentage(percent_x),
            Constraint::Percentage((100 - percent_x) / 2),
        ])
        .split(popup_layout[1])[1]
}
