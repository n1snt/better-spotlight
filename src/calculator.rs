pub fn evaluate(input: &str) -> Option<String> {
    if input.len() > 1024 {
        return None;
    }
    let mut parser = Parser(input.as_bytes());
    let result = parser.sum()?;
    if parser.peek().is_some() || !result.is_finite() {
        return None;
    }
    // Round the display to 15 significant digits (e.g. 0.1 + 0.2).
    let rounded: f64 = format!("{result:.14e}").parse().ok()?;
    let rounded = if rounded.is_finite() { rounded } else { result };
    Some(if rounded == 0.0 {
        "0".into()
    } else if !(1e-9..1e15).contains(&rounded.abs()) {
        format!("{rounded:e}")
    } else {
        rounded.to_string()
    })
}

struct Parser<'a>(&'a [u8]);

impl Parser<'_> {
    fn peek(&mut self) -> Option<u8> {
        self.0 = self.0.trim_ascii_start();
        self.0.first().copied()
    }

    fn sum(&mut self) -> Option<f64> {
        let mut value = self.product()?;
        while let Some(op @ (b'+' | b'-')) = self.peek() {
            self.0 = &self.0[1..];
            let rhs = self.product()?;
            value = if op == b'+' { value + rhs } else { value - rhs };
        }
        value.is_finite().then_some(value)
    }

    fn product(&mut self) -> Option<f64> {
        let mut value = self.atom()?;
        while let Some(op @ (b'*' | b'/')) = self.peek() {
            self.0 = &self.0[1..];
            let rhs = self.atom()?;
            if op == b'/' && rhs == 0.0 {
                return None;
            }
            value = if op == b'*' { value * rhs } else { value / rhs };
        }
        value.is_finite().then_some(value)
    }

    fn atom(&mut self) -> Option<f64> {
        let mut sign = 1.0;
        while let Some(op @ (b'-' | b'+')) = self.peek() {
            self.0 = &self.0[1..];
            if op == b'-' {
                sign = -sign;
            }
        }
        if self.peek()? == b'(' {
            self.0 = &self.0[1..];
            let value = self.sum()?;
            if self.peek()? != b')' {
                return None;
            }
            self.0 = &self.0[1..];
            return Some(sign * value);
        }
        let end = self
            .0
            .iter()
            .position(|c| !c.is_ascii_digit() && *c != b'.')
            .unwrap_or(self.0.len());
        let (number, rest) = self.0.split_at(end);
        self.0 = rest;
        let value = sign * str::from_utf8(number).ok()?.parse::<f64>().ok()?;
        value.is_finite().then_some(value)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn arithmetic_examples() {
        for (expr, expected) in [
            ("(18 + 7) * 4", "100"),
            ("3 - 2 * -.5", "4"),
            ("8/4/2", "1"),
            ("0.1 + 0.2", "0.3"),
            ("-(3 - 3)", "0"),
        ] {
            assert_eq!(evaluate(expr).as_deref(), Some(expected));
        }
    }

    #[test]
    fn invalid_input_has_no_result() {
        for expr in ["", "2+", "(3", "2/0", "1..2", "2 3", "Safari", "2**4"] {
            assert_eq!(evaluate(expr), None, "{expr}");
        }
        assert!(evaluate(&"(".repeat(1025)).is_none());
        assert!(evaluate(&format!("1/{}", "9".repeat(400))).is_none());
    }
}
