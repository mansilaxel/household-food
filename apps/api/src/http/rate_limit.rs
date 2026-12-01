use std::{
    collections::HashMap,
    sync::{Arc, Mutex},
    time::{Duration, Instant},
};

use crate::http::error::AppError;

#[derive(Clone)]
pub struct RateLimiter {
    max_requests: u32,
    window: Duration,
    entries: Arc<Mutex<HashMap<String, WindowState>>>,
}

struct WindowState {
    count: u32,
    window_start: Instant,
}

impl RateLimiter {
    pub fn new(max_requests: u32, window: Duration) -> Self {
        Self {
            max_requests,
            window,
            entries: Arc::new(Mutex::new(HashMap::new())),
        }
    }

    pub fn default_auth() -> Self {
        Self::new(20, Duration::from_secs(60))
    }

    pub fn check(&self, bucket: &str, key: &str) -> Result<(), AppError> {
        let now = Instant::now();
        let composite = format!("{bucket}:{key}");
        let mut guard = self.entries.lock().unwrap_or_else(|e| e.into_inner());

        // Periodically prune expired windows to bound memory.
        if guard.len() > 2_048 {
            guard.retain(|_, state| now.duration_since(state.window_start) < self.window);
        }

        let entry = guard.entry(composite).or_insert(WindowState {
            count: 0,
            window_start: now,
        });

        if now.duration_since(entry.window_start) >= self.window {
            entry.count = 0;
            entry.window_start = now;
        }

        if entry.count >= self.max_requests {
            return Err(AppError::too_many_requests(
                "Too many attempts. Please wait a moment and try again.",
            ));
        }

        entry.count += 1;
        Ok(())
    }
}
