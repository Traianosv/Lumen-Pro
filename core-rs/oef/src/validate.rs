//! Validation against `spec/oef/schema.json` (draft 2020-12). Every write
//! goes through here first.

use std::sync::OnceLock;

use serde_json::Value;

use crate::error::{Error, Result};

const SCHEMA_SOURCE: &str = include_str!("../../../spec/oef/schema.json");

struct Validators {
    edit: jsonschema::Validator,
    history: jsonschema::Validator,
}

/// The parsed OEF schema.
pub fn schema() -> &'static Value {
    static SCHEMA: OnceLock<Value> = OnceLock::new();
    SCHEMA.get_or_init(|| {
        serde_json::from_str(SCHEMA_SOURCE).expect("spec/oef/schema.json is valid JSON")
    })
}

fn validators() -> &'static Validators {
    static VALIDATORS: OnceLock<Validators> = OnceLock::new();
    VALIDATORS.get_or_init(|| {
        let root = schema();
        // Formats (date-time) are annotations by default in 2020-12; assert them.
        let edit = jsonschema::draft202012::options()
            .should_validate_formats(true)
            .build(root)
            .expect("OEF schema compiles");
        // The history-line schema is a $def of the same document; wrap it so
        // its internal $refs still resolve against the root.
        let mut history_schema = root.clone();
        history_schema["$ref"] = Value::String("#/$defs/history_entry".to_string());
        let history = jsonschema::draft202012::options()
            .should_validate_formats(true)
            .build(&history_schema)
            .expect("OEF history schema compiles");
        Validators { edit, history }
    })
}

fn collect(validator: &jsonschema::Validator, value: &Value) -> Result<()> {
    let errors: Vec<String> = validator
        .iter_errors(value)
        .map(|e| format!("{} at '{}'", e, e.instance_path()))
        .collect();
    if errors.is_empty() {
        Ok(())
    } else {
        Err(Error::Schema(errors))
    }
}

/// Validates an `edit.json` document, including checks JSON Schema cannot
/// express (strictly increasing curve x values, crop rect ordering).
pub fn validate_edit(value: &Value) -> Result<()> {
    collect(&validators().edit, value)?;
    let mut errors = Vec::new();
    if let Some(curves) = value.pointer("/global/curve").and_then(Value::as_object) {
        for (name, points) in curves {
            let xs: Vec<f64> = points
                .as_array()
                .into_iter()
                .flatten()
                .filter_map(|p| p.get(0).and_then(Value::as_f64))
                .collect();
            if xs.windows(2).any(|w| w[1] <= w[0]) {
                errors.push(format!(
                    "curve '{name}' x values must be strictly increasing"
                ));
            }
        }
    }
    if let Some(rect) = value.pointer("/crop/rect").and_then(Value::as_array) {
        let r: Vec<f64> = rect.iter().filter_map(Value::as_f64).collect();
        if r.len() == 4 && (r[2] <= r[0] || r[3] <= r[1]) {
            errors.push("crop rect must have right > left and bottom > top".to_string());
        }
    }
    if errors.is_empty() {
        Ok(())
    } else {
        Err(Error::Schema(errors))
    }
}

/// Validates one `history.jsonl` line.
pub fn validate_history_entry(value: &Value) -> Result<()> {
    collect(&validators().history, value)
}
