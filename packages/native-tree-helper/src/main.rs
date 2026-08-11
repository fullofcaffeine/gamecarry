#![forbid(unsafe_code)]

use std::io::{self, Read, Write};

use contained_tree_helper::protocol::{MessageType, encode};

const USAGE_REJECTED: &str = "contained tree helper accepts no command-line arguments\n";
const OPERATIONS_DISABLED: &str = "contained tree helper operations are not enabled\n";
const INTERNAL_FAILURE: &str = "contained tree helper could not write its greeting\n";

fn run() -> Result<bool, io::Error> {
    let hello = encode(MessageType::Hello, 0, &[])
        .map_err(|_| io::Error::other("fixed hello frame was invalid"))?;
    let mut stdout = io::stdout().lock();
    stdout.write_all(&hello)?;
    stdout.flush()?;

    let mut first_input_byte = [0_u8; 1];
    let received_input = io::stdin().lock().read(&mut first_input_byte)? != 0;
    Ok(received_input)
}

fn main() {
    if std::env::args_os().len() != 1 {
        eprint!("{USAGE_REJECTED}");
        std::process::exit(64);
    }

    match run() {
        Ok(false) => {}
        Ok(true) => {
            eprint!("{OPERATIONS_DISABLED}");
            std::process::exit(65);
        }
        Err(_) => {
            eprint!("{INTERNAL_FAILURE}");
            std::process::exit(70);
        }
    }
}
