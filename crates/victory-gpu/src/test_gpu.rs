//! How GPU tests treat a missing adapter (tests only).
//!
//! `VICTORY_GPU_TESTS` unset or `0`: the test skips, saying so on stderr (the harness still
//! counts it as passed, as before). Set to anything else (say `1` on a machine with a card and
//! WARP): a missing adapter fails the test, so a run that was meant to exercise the GPU cannot
//! pass without doing it.

/// What a test helper returns when it found no `what`: `None` (skip, loudly) or a panic.
pub(crate) fn missing<T>(what: &str) -> Option<T> {
    if strict() {
        panic!("no {what}, and VICTORY_GPU_TESTS asks for GPU tests to run");
    }
    eprintln!("SKIPPED: no {what} (set VICTORY_GPU_TESTS=1 to fail instead)");
    None
}

fn strict() -> bool {
    std::env::var("VICTORY_GPU_TESTS").is_ok_and(|v| !v.is_empty() && v != "0")
}

#[cfg(test)]
mod tests {
    #[test]
    fn a_missing_adapter_skips_unless_asked_for() {
        // The variable is read per call; this test only checks the unset case, which is how
        // CI runs (setting it here would race the other tests).
        if std::env::var_os("VICTORY_GPU_TESTS").is_none() {
            assert!(super::missing::<()>("thing").is_none());
        }
    }
}
