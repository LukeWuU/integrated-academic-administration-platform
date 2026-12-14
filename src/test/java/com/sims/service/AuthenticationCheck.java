package com.sims.service;

import com.sims.config.PermissionCatalog;
import com.sims.model.AuthenticatedUser;
import com.sims.util.DatabaseConnection;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.Arrays;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;

/** Exercises the authentication service against local demonstration accounts. */
public final class AuthenticationCheck {
    private record Fixture(String username, String role, String owner, String displayName) { }
    private static final Fixture[] FIXTURES = {
        new Fixture("admin", "ADMINISTRATOR", "A0001", "System Administrator"),
        new Fixture("T20240001", "TEACHER", "T20240001", "Demo Teacher One"),
        new Fixture("T20240002", "TEACHER", "T20240002", "Demo Teacher Two"),
        new Fixture("S20240001", "STUDENT", "S20240001", "Demo Student One"),
        new Fixture("S20240002", "STUDENT", "S20240002", "Demo Student Two"),
        new Fixture("S20240003", "STUDENT", "S20240003", "Demo Student Three"),
        new Fixture("S20240004", "STUDENT", "S20240004", "Demo Student Four")
    };
    private static final int EXPECTED_TESTS = 18;
    private static int total, passed;

    private static void check(String name, boolean ok) {
        total++;
        if (ok) passed++;
        System.out.println((ok ? "[PASS] " : "[FAIL] ") + name);
    }

    private static char[] password(int index) {
        String value = System.getenv("SIMS_AUTH_TEST_PASSWORD_" + (index + 1));
        if (value == null || value.isEmpty()) throw new IllegalStateException("Test credential missing.");
        return value.toCharArray();
    }

    private static boolean matches(Optional<AuthenticatedUser> result, Fixture fixture) {
        return result.filter(user -> user.accountId() > 0
            && user.username().equals(fixture.username())
            && user.roleId().equals(fixture.role())
            && user.accountType().equals(fixture.role())
            && user.ownerId().equals(fixture.owner())
            && user.displayName().equals(fixture.displayName())
            && user.permissions().equals(Set.copyOf(PermissionCatalog.ROLE_PERMISSIONS.get(fixture.role()))))
            .isPresent();
    }

    public static void main(String[] args) throws Exception {
        AuthenticationService service = new AuthenticationService();
        for (int i = 0; i < FIXTURES.length; i++) {
            Fixture fixture = FIXTURES[i];
            char[] secret = password(i);
            try {
                check("Identity and permissions: " + fixture.username(),
                    matches(service.authenticate(fixture.username(), secret), fixture));
            } finally { Arrays.fill(secret, '\0'); }
        }
        char[] admin = password(0);
        char[] wrong = admin.clone();
        wrong[0] = wrong[0] == 'A' ? 'B' : 'A';
        char[] student = password(3);
        try {
            check("Incorrect password rejection", service.authenticate("admin", wrong).isEmpty());
            check("Unknown username rejection", service.authenticate("missing-account", admin).isEmpty());
            check("SQL metacharacter input rejection", service.authenticate("admin' OR '1'='1", admin).isEmpty());
            check("Null username rejection", service.authenticate(null, admin).isEmpty());
            check("Empty password rejection", service.authenticate("admin", new char[0]).isEmpty());
            check("Case variant rejection", service.authenticate("ADMIN", admin).isEmpty());
            check("Cross-account password rejection", service.authenticate("admin", student).isEmpty());
            Optional<AuthenticatedUser> studentUser = service.authenticate("S20240001", student);
            check("Student administrative permission denied", studentUser.isPresent()
                && !studentUser.get().hasPermission("system.manage"));
            try (Connection connection = DatabaseConnection.getConnection()) {
                connection.setAutoCommit(false);
                try (PreparedStatement update = connection.prepareStatement(
                        "UPDATE user_account SET enabled=0 WHERE username=? AND enabled=1")) {
                    update.setString(1, "admin");
                    if (update.executeUpdate() != 1) throw new IllegalStateException("Expected enabled administrator.");
                    check("Disabled account rejection", service.authenticate(connection, "admin", admin).isEmpty());
                } finally { connection.rollback(); }
            }
            check("Account restored after rollback", matches(service.authenticate("admin", admin), FIXTURES[0]));
            try (Connection connection = DatabaseConnection.getConnection();
                 PreparedStatement query = connection.prepareStatement(
                     "SELECT COUNT(*), COALESCE(SUM(enabled=1),0) FROM user_account");
                 ResultSet rows = query.executeQuery()) {
                check("Account count and enabled state preserved", rows.next()
                    && rows.getInt(1) == 7 && rows.getInt(2) == 7);
            }
        } finally {
            Arrays.fill(admin, '\0'); Arrays.fill(wrong, '\0'); Arrays.fill(student, '\0');
        }
        System.out.println("Total Tests: " + total);
        System.out.println("Passed: " + passed);
        System.out.println("Failed: " + (total - passed));
        System.out.printf(Locale.US, "Pass Rate: %.2f%%%n", 100.0 * passed / total);
        boolean ok = total == EXPECTED_TESTS && passed == total;
        System.out.println("OVERALL RESULT: " + (ok ? "PASS" : "FAIL"));
        if (!ok) System.exit(1);
    }
}
