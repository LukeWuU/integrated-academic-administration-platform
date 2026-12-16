package com.sims.controller;

import com.sims.model.AuthenticatedUser;
import java.util.Set;

/** Verifies session policy boundaries and authorization decisions. */
public final class SessionPolicyCheck {
    private static int total;
    private static int passed;

    private static void check(String name, boolean result) {
        total++;
        if (result) passed++;
        System.out.println((result ? "[PASS] " : "[FAIL] ") + name);
    }

    public static void main(String[] args) {
        long start = 123456L;
        long limit = SessionPolicy.MAX_AGE_NANOS;
        AuthenticatedUser admin = new AuthenticatedUser(1L, "admin", "ADMINISTRATOR",
                "ADMINISTRATOR", "A0001", "Administrator", Set.of("system.manage"));
        AuthenticatedUser reduced = new AuthenticatedUser(1L, "admin", "ADMINISTRATOR",
                "ADMINISTRATOR", "A0001", "Administrator", Set.of());
        AuthenticatedUser student = new AuthenticatedUser(2L, "student", "STUDENT",
                "STUDENT", "S0001", "Student", Set.of("profile.read.self"));
        AuthenticatedUser teacher = new AuthenticatedUser(3L, "teacher", "TEACHER",
                "TEACHER", "T0001", "Teacher", Set.of("system.manage"));
        int idleSeconds = SessionPolicy.IDLE_SECONDS;
        check("Idle timeout configuration", idleSeconds == 1800);
        check("Absolute timeout configuration", limit == 28800000000000L);
        check("New authenticated session", SessionPolicy.active(start, start));
        check("Last valid nanosecond", SessionPolicy.active(start, start + limit - 1));
        check("Expired session", !SessionPolicy.active(start, start + limit));
        check("Missing authentication timestamp", !SessionPolicy.active(null, start));
        check("Invalid elapsed time", !SessionPolicy.active(start, start - 1));
        check("Unchanged enabled account", SessionPolicy.unchanged(admin, admin, true));
        check("Disabled account rejected", !SessionPolicy.unchanged(admin, admin, false));
        check("Missing account rejected", !SessionPolicy.unchanged(admin, null, true));
        check("Changed permissions invalidate session", !SessionPolicy.unchanged(admin, reduced, true));
        check("Changed identity invalidates session", !SessionPolicy.unchanged(admin, student, true));
        check("Administrator authorized", SessionPolicy.canManage(admin));
        check("Administrator without permission denied", !SessionPolicy.canManage(reduced));
        check("Student denied", !SessionPolicy.canManage(student));
        check("Teacher with inappropriate permission denied", !SessionPolicy.canManage(teacher));
        check("Anonymous user denied", !SessionPolicy.canManage(null));
        boolean success = total == 17 && passed == total;
        System.out.println("Total Tests: " + total);
        System.out.println("Passed: " + passed);
        System.out.println("Failed: " + (total - passed));
        System.out.println("OVERALL RESULT: " + (success ? "PASS" : "FAIL"));
        if (!success) System.exit(1);
    }
}
