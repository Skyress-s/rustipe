use std::fs;

fn main() {
    let content = fs::read_to_string("recipes/tasty_one_pot.toml").unwrap();
    println!("Content:\n{}", content);
    
    let result: Result<serde_json::Value, _> = toml::from_str(&content);
    match result {
        Ok(v) => println!("Parsed OK: {:?}", v),
        Err(e) => println!("Parse error: {}", e),
    }
}
