package com.sims.controller;

import com.sims.model.AuthenticatedUser;

/** Defines the lifetime and access rules for authenticated sessions. */
final class SessionPolicy {
    static final int IDLE_SECONDS = 30 * 60;
    static final long MAX_AGE_NANOS = 8L * 60 * 60 * 1_000_000_000L;
    static final String SIGNED_IN_AT = "signedInAtNanos";

    private SessionPolicy() { }

    static boolean active(Long signedInAt, long now) {
        if (signedInAt == null) return false;
        long elapsed = now - signedInAt;
        return elapsed >= 0 && elapsed < MAX_AGE_NANOS;
    }

    static boolean unchanged(AuthenticatedUser previous, AuthenticatedUser current,
            boolean enabled) {
        return enabled && previous != null && previous.equals(current);
    }

    static boolean canManage(AuthenticatedUser user) {
        return user != null && "ADMINISTRATOR".equals(user.accountType())
                && user.hasPermission("system.manage");
    }
}
