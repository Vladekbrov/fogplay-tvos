//! Минимальный JSON: парсер + сериализатор без внешних зависимостей.
//!
//! Зачем свой: ядро линкуется статикой в tvOS-приложение, и любая внешняя
//! крейт-зависимость тянет за собой build-скрипты и target-feature'ы,
//! которые не собираются под Apple TV. Плюс живой сервер FogPlay отдаёт
//! числа строками ("35") и целые числа там, где ждёшь строку (service_fee: 0),
//! поэтому числовые аксессоры здесь приводят типы, а не теряют поле.

use std::collections::BTreeMap;
use std::fmt;

/// JSON-значение. Объект — отсортированная карта, чтобы сериализация была
/// детерминированной (нужно для сравнения в тестах и для подписи запросов).
#[derive(Debug, Clone, PartialEq)]
pub enum Json {
    Null,
    Bool(bool),
    Int(i64),
    Double(f64),
    String(String),
    Array(Vec<Json>),
    Object(BTreeMap<String, Json>),
}

/// Ошибка разбора с позицией в байтах.
#[derive(Debug, Clone, PartialEq)]
pub struct ParseError {
    pub message: String,
    pub position: usize,
}

impl fmt::Display for ParseError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "JSON error at byte {}: {}", self.position, self.message)
    }
}

impl std::error::Error for ParseError {}

pub type JsonResult<T> = Result<T, ParseError>;

impl Json {
    // ---------- конструкторы ----------

    pub fn object() -> Json {
        Json::Object(BTreeMap::new())
    }

    pub fn array() -> Json {
        Json::Array(Vec::new())
    }

    pub fn s(value: impl Into<String>) -> Json {
        Json::String(value.into())
    }

    pub fn i(value: i64) -> Json {
        Json::Int(value)
    }

    pub fn b(value: bool) -> Json {
        Json::Bool(value)
    }

    // ---------- доступ к объекту ----------

    pub fn get(&self, key: &str) -> Option<&Json> {
        match self {
            Json::Object(map) => map.get(key),
            _ => None,
        }
    }

    pub fn insert(&mut self, key: &str, value: Json) {
        if let Json::Object(map) = self {
            map.insert(key.to_string(), value);
        }
    }

    /// Первое непустое строковое поле из списка ключей.
    ///
    /// Сервер отвечает то camelCase, то snake_case в разных ручках —
    /// поэтому каждое поле читается по обоим вариантам.
    pub fn str_any(&self, keys: &[&str]) -> Option<String> {
        for key in keys {
            if let Some(value) = self.get(key) {
                if let Some(text) = value.as_string() {
                    if !text.is_empty() {
                        return Some(text);
                    }
                }
            }
        }
        None
    }

    // ---------- типизированные аксессоры (с приведением) ----------

    pub fn as_string(&self) -> Option<String> {
        match self {
            Json::String(text) => Some(text.clone()),
            // Сервер присылает числа там, где ждём строку (service_fee: 0).
            Json::Int(value) => Some(value.to_string()),
            Json::Double(value) => Some(format_double(*value)),
            Json::Bool(value) => Some(value.to_string()),
            _ => None,
        }
    }

    pub fn as_int(&self) -> Option<i64> {
        match self {
            Json::Int(value) => Some(*value),
            Json::Double(value) if value.fract() == 0.0 => Some(*value as i64),
            // Живой сервер: price_with_discount: "35", paymentAmount: "35,00"
            Json::String(text) => parse_number(text),
            _ => None,
        }
    }

    pub fn as_double(&self) -> Option<f64> {
        match self {
            Json::Double(value) => Some(*value),
            Json::Int(value) => Some(*value as f64),
            Json::String(text) => parse_number(text).map(|v| v as f64),
            _ => None,
        }
    }

    pub fn as_bool(&self) -> Option<bool> {
        match self {
            Json::Bool(value) => Some(*value),
            Json::Int(value) => Some(*value != 0),
            Json::String(text) => match text.as_str() {
                "true" | "1" => Some(true),
                "false" | "0" | "" => Some(false),
                _ => None,
            },
            _ => None,
        }
    }

    pub fn as_array(&self) -> Option<&Vec<Json>> {
        match self {
            Json::Array(items) => Some(items),
            _ => None,
        }
    }

    pub fn as_object(&self) -> Option<&BTreeMap<String, Json>> {
        match self {
            Json::Object(map) => Some(map),
            _ => None,
        }
    }

    // ---------- сериализация ----------

    pub fn to_string_pretty(&self) -> String {
        let mut out = String::new();
        self.write_pretty(&mut out, 0);
        out
    }

    fn write_pretty(&self, out: &mut String, indent: usize) {
        let pad = "  ".repeat(indent);
        let pad_inner = "  ".repeat(indent + 1);
        match self {
            Json::Null => out.push_str("null"),
            Json::Bool(v) => out.push_str(if *v { "true" } else { "false" }),
            Json::Int(v) => out.push_str(&v.to_string()),
            Json::Double(v) => out.push_str(&format_double(*v)),
            Json::String(v) => write_json_string(out, v),
            Json::Array(items) => {
                if items.is_empty() {
                    out.push_str("[]");
                    return;
                }
                out.push_str("[\n");
                for (index, item) in items.iter().enumerate() {
                    out.push_str(&pad_inner);
                    item.write_pretty(out, indent + 1);
                    if index + 1 < items.len() {
                        out.push(',');
                    }
                    out.push('\n');
                }
                out.push_str(&pad);
                out.push(']');
            }
            Json::Object(map) => {
                if map.is_empty() {
                    out.push_str("{}");
                    return;
                }
                out.push_str("{\n");
                let count = map.len();
                for (index, (key, value)) in map.iter().enumerate() {
                    out.push_str(&pad_inner);
                    write_json_string(out, key);
                    out.push_str(": ");
                    value.write_pretty(out, indent + 1);
                    if index + 1 < count {
                        out.push(',');
                    }
                    out.push('\n');
                }
                out.push_str(&pad);
                out.push('}');
            }
        }
    }
}

/// «120.0» -> «120», иное — как есть (без хвоста .0).
pub fn format_double(value: f64) -> String {
    if value.fract() == 0.0 && value.abs() < 1e15 {
        format!("{}", *value as i64)
    } else {
        format!("{}", value)
    }
}

/// Число из строки: «35», «35.00», «35,00» (запятая — десятичный разделитель).
fn parse_number(text: &str) -> Option<i64> {
    let normalized = text.trim().replace(',', ".");
    if normalized.is_empty() {
        return None;
    }
    if let Ok(value) = normalized.parse::<i64>() {
        return Some(value);
    }
    normalized.parse::<f64>().ok().map(|v| v.round() as i64)
}

fn write_json_string(out: &mut String, value: &str) {
    out.push('"');
    for ch in value.chars() {
        match ch {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < 0x20 => out.push_str(&format!("\\u{:04x}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
}

// ---------- парсер ----------

pub fn parse(input: &str) -> JsonResult<Json> {
    let bytes = input.as_bytes();
    let mut parser = Parser { bytes, position: 0 };
    parser.skip_whitespace();
    let value = parser.parse_value()?;
    parser.skip_whitespace();
    if parser.position != bytes.len() {
        return Err(parser.error("trailing characters after JSON value"));
    }
    Ok(value)
}

struct Parser<'a> {
    bytes: &'a [u8],
    position: usize,
}

impl<'a> Parser<'a> {
    fn error(&self, message: &str) -> ParseError {
        ParseError {
            message: message.to_string(),
            position: self.position,
        }
    }

    fn skip_whitespace(&mut self) {
        while self.position < self.bytes.len() {
            match self.bytes[self.position] {
                b' ' | b'\t' | b'\n' | b'\r' => self.position += 1,
                _ => break,
            }
        }
    }

    fn peek(&self) -> Option<u8> {
        self.bytes.get(self.position).copied()
    }

    fn expect(&mut self, byte: u8) -> JsonResult<()> {
        if self.peek() == Some(byte) {
            self.position += 1;
            Ok(())
        } else {
            Err(self.error(&format!("expected '{}'", byte as char)))
        }
    }

    fn parse_value(&mut self) -> JsonResult<Json> {
        self.skip_whitespace();
        match self.peek() {
            Some(b'{') => self.parse_object(),
            Some(b'[') => self.parse_array(),
            Some(b'"') => Ok(Json::String(self.parse_string()?)),
            Some(b't') | Some(b'f') => self.parse_bool(),
            Some(b'n') => self.parse_null(),
            Some(c) if c == b'-' || c.is_ascii_digit() => self.parse_number(),
            _ => Err(self.error("unexpected end of input")),
        }
    }

    fn parse_object(&mut self) -> JsonResult<Json> {
        self.expect(b'{')?;
        let mut map = BTreeMap::new();
        self.skip_whitespace();
        if self.peek() == Some(b'}') {
            self.position += 1;
            return Ok(Json::Object(map));
        }
        loop {
            self.skip_whitespace();
            let key = self.parse_string()?;
            self.skip_whitespace();
            self.expect(b':')?;
            let value = self.parse_value()?;
            map.insert(key, value);
            self.skip_whitespace();
            match self.peek() {
                Some(b',') => {
                    self.position += 1;
                }
                Some(b'}') => {
                    self.position += 1;
                    break;
                }
                _ => return Err(self.error("expected ',' or '}' in object")),
            }
        }
        Ok(Json::Object(map))
    }

    fn parse_array(&mut self) -> JsonResult<Json> {
        self.expect(b'[')?;
        let mut items = Vec::new();
        self.skip_whitespace();
        if self.peek() == Some(b']') {
            self.position += 1;
            return Ok(Json::Array(items));
        }
        loop {
            let value = self.parse_value()?;
            items.push(value);
            self.skip_whitespace();
            match self.peek() {
                Some(b',') => {
                    self.position += 1;
                }
                Some(b']') => {
                    self.position += 1;
                    break;
                }
                _ => return Err(self.error("expected ',' or ']' in array")),
            }
        }
        Ok(Json::Array(items))
    }

    fn parse_string(&mut self) -> JsonResult<String> {
        self.expect(b'"')?;
        let mut out = String::new();
        loop {
            let byte = self.peek().ok_or_else(|| self.error("unterminated string"))?;
            self.position += 1;
            match byte {
                b'"' => break,
                b'\\' => {
                    let escape = self.peek().ok_or_else(|| self.error("unterminated escape"))?;
                    self.position += 1;
                    match escape {
                        b'"' => out.push('"'),
                        b'\\' => out.push('\\'),
                        b'/' => out.push('/'),
                        b'n' => out.push('\n'),
                        b'r' => out.push('\r'),
                        b't' => out.push('\t'),
                        b'b' => out.push('\u{0008}'),
                        b'f' => out.push('\u{000C}'),
                        b'u' => {
                            let code = self.parse_hex4()?;
                            // Суррогатная пара
                            if (0xD800..0xDC00).contains(&code) {
                                if self.peek() == Some(b'\\') {
                                    self.position += 1;
                                    self.expect(b'u')?;
                                    let low = self.parse_hex4()?;
                                    let combined = 0x10000
                                        + (((code as u32) - 0xD800) << 10)
                                        + ((low as u32) - 0xDC00);
                                    if let Some(ch) = char::from_u32(combined) {
                                        out.push(ch);
                                    }
                                } else {
                                    return Err(self.error("expected low surrogate"));
                                }
                            } else if let Some(ch) = char::from_u32(code as u32) {
                                out.push(ch);
                            }
                        }
                        _ => return Err(self.error("invalid escape sequence")),
                    }
                }
                _ => {
                    // Собираем UTF-8 из сырых байтов
                    let start = self.position - 1;
                    let mut end = self.position;
                    while end < self.bytes.len() && (self.bytes[end] & 0xC0) == 0x80 {
                        end += 1;
                    }
                    let slice = &self.bytes[start..end];
                    match std::str::from_utf8(slice) {
                        Ok(text) => out.push_str(text),
                        Err(_) => out.push('\u{FFFD}'),
                    }
                    self.position = end;
                }
            }
        }
        Ok(out)
    }

    fn parse_hex4(&mut self) -> JsonResult<u16> {
        if self.position + 4 > self.bytes.len() {
            return Err(self.error("truncated \\u escape"));
        }
        let text = std::str::from_utf8(&self.bytes[self.position..self.position + 4])
            .map_err(|_| self.error("invalid \\u escape"))?;
        let value = u16::from_str_radix(text, 16).map_err(|_| self.error("invalid hex digit"))?;
        self.position += 4;
        Ok(value)
    }

    fn parse_bool(&mut self) -> JsonResult<Json> {
        if self.bytes[self.position..].starts_with(b"true") {
            self.position += 4;
            Ok(Json::Bool(true))
        } else if self.bytes[self.position..].starts_with(b"false") {
            self.position += 5;
            Ok(Json::Bool(false))
        } else {
            Err(self.error("invalid literal"))
        }
    }

    fn parse_null(&mut self) -> JsonResult<Json> {
        if self.bytes[self.position..].starts_with(b"null") {
            self.position += 4;
            Ok(Json::Null)
        } else {
            Err(self.error("invalid literal"))
        }
    }

    fn parse_number(&mut self) -> JsonResult<Json> {
        let start = self.position;
        if self.peek() == Some(b'-') {
            self.position += 1;
        }
        let mut is_double = false;
        while let Some(byte) = self.peek() {
            match byte {
                b'0'..=b'9' => self.position += 1,
                b'.' | b'e' | b'E' | b'+' | b'-' => {
                    is_double = true;
                    self.position += 1;
                }
                _ => break,
            }
        }
        let text = std::str::from_utf8(&self.bytes[start..self.position])
            .map_err(|_| self.error("invalid number"))?;
        if is_double {
            text.parse::<f64>()
                .map(Json::Double)
                .map_err(|_| self.error("invalid number"))
        } else {
            match text.parse::<i64>() {
                Ok(value) => Ok(Json::Int(value)),
                Err(_) => text
                    .parse::<f64>()
                    .map(Json::Double)
                    .map_err(|_| self.error("invalid number")),
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_object_and_array() {
        let value = parse(r#"{"a":1,"b":[true,null,"x"]}"#).unwrap();
        assert_eq!(value.get("a").unwrap().as_int(), Some(1));
        let items = value.get("b").unwrap().as_array().unwrap();
        assert_eq!(items.len(), 3);
        assert_eq!(items[0].as_bool(), Some(true));
        assert!(items[1] == Json::Null);
        assert_eq!(items[2].as_string().as_deref(), Some("x"));
    }

    #[test]
    fn coerces_numeric_strings() {
        // Живой сервер: price_with_discount: "35"
        let value = parse(r#"{"p":"35","q":"35,00","r":0}"#).unwrap();
        assert_eq!(value.get("p").unwrap().as_double(), Some(35.0));
        assert_eq!(value.get("q").unwrap().as_double(), Some(35.0));
        assert_eq!(value.get("r").unwrap().as_string().as_deref(), Some("0"));
    }

    #[test]
    fn rejects_broken_json() {
        assert!(parse("{\"a\":}").is_err());
        assert!(parse("").is_err());
        assert!(parse("{} trailing").is_err());
    }

    #[test]
    fn round_trips_unicode() {
        let value = parse(r#"{"name":"Игры"}"#).unwrap();
        assert_eq!(value.get("name").unwrap().as_string().as_deref(), Some("Игры"));
        assert!(value.to_string_pretty().contains("Игры"));
    }
}