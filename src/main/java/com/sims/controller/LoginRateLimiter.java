package com.sims.controller;

import java.util.HashMap;
import java.util.Map;

/** Bounded fixed-window request limit for a single application instance. */
final class LoginRateLimiter {
    private record Window(long started, int count) { }
    private final Map<String, Window> windows = new HashMap<>();
    private final int limit;
    private final int maxKeys;
    private final long windowMillis;

    LoginRateLimiter(int limit, long windowMillis, int maxKeys) {
        if (limit < 1 || windowMillis < 1 || maxKeys < 1) {
            throw new IllegalArgumentException("Invalid rate limit configuration.");
        }
        this.limit = limit;
        this.windowMillis = windowMillis;
        this.maxKeys = maxKeys;
    }

    synchronized boolean allow(String key, long now) {
        windows.entrySet().removeIf(entry -> now - entry.getValue().started() >= windowMillis);
        Window window = windows.get(key);
        if (window == null) {
            if (windows.size() >= maxKeys) return false;
            windows.put(key, new Window(now, 1));
            return true;
        }
        if (window.count() >= limit) return false;
        windows.put(key, new Window(window.started(), window.count() + 1));
        return true;
    }
}
