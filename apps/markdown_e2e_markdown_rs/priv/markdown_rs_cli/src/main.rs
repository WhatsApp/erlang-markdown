use std::env;
use std::fs;
use std::io::{self, Read, Write};

fn main() {
    match run() {
        Ok(()) => {}
        Err(error) => {
            let _ = writeln!(io::stderr(), "{error}");
            std::process::exit(1);
        }
    }
}

fn run() -> Result<(), Box<dyn std::error::Error>> {
    let mut args = env::args().skip(1);
    match args.next().as_deref() {
        Some("--version") => {
            println!("markdown-rs-render {}", env!("CARGO_PKG_VERSION"));
        }
        Some(path) => {
            let markdown = fs::read_to_string(path)?;
            print!("{}", markdown::to_html(&markdown));
        }
        None => {
            let mut markdown = String::new();
            io::stdin().read_to_string(&mut markdown)?;
            print!("{}", markdown::to_html(&markdown));
        }
    }
    Ok(())
}
