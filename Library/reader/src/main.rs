//! Text-only HTML reader. No script, form, cookie or subresource handling.
use html5gum::{Token, Tokenizer};
use std::io::{self, Read};

fn clean(bytes: &[u8], limit: usize) -> String {
    String::from_utf8_lossy(bytes)
        .split_whitespace().collect::<Vec<_>>().join(" ")
        .chars().filter(|c| !c.is_control()).take(limit).collect()
}

fn main() -> io::Result<()> {
    let mut html = Vec::new();
    io::stdin().take(2_097_152).read_to_end(&mut html)?;
    let mut section = String::new();
    let mut hidden = false;
    let mut link = String::new();
    let mut label = String::new();
    let mut count = 0;
    for token in Tokenizer::new(html.as_slice()).flatten() {
        if count >= 500 { break; }
        match token {
            Token::StartTag(tag) => {
                let name = clean(&tag.name, 16);
                if matches!(name.as_str(), "style" | "script" | "svg") { hidden = true; }
                if hidden { continue; }
                if name == "a" {
                    link = tag.attributes.get(b"href".as_slice())
                        .map_or_else(String::new, |url| clean(url, 2048));
                    label.clear();
                } else if matches!(name.as_str(), "title" | "p" | "h1" | "h2" | "h3" | "li") {
                    section = name;
                }
            }
            Token::String(bytes) if !hidden => {
                let text = clean(&bytes, 400);
                if text.is_empty() { continue; }
                if !link.is_empty() {
                    if label.len() < 150 { label.push_str(&text); label.push(' '); }
                } else if !section.is_empty() {
                    println!("text\t{text}");
                    count += 1;
                }
            }
            Token::EndTag(tag) => {
                let name = clean(&tag.name, 16);
                if matches!(name.as_str(), "style" | "script" | "svg") { hidden = false; }
                if name == "a" && !link.is_empty() {
                    println!("link\t{}\t{}", link, label.trim());
                    count += 1;
                    link.clear();
                }
                if name == section { section.clear(); }
            }
            _ => {}
        }
    }
    Ok(())
}
