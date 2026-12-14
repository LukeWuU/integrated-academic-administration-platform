package com.sims;

import com.sims.config.PermissionCatalog;
import com.sims.util.DatabaseConnection;
import com.sims.util.PasswordUtil;
import java.sql.*;
import java.util.*;

/** Initializes local application accounts and verifies access-control data. */
public final class AccountBootstrap {
    private record Account(String username, String role, String owner) { }
    private static final List<Account> ACCOUNTS = List.of(
        new Account("admin", "ADMINISTRATOR", "A0001"),
        new Account("T20240001", "TEACHER", "T20240001"),
        new Account("T20240002", "TEACHER", "T20240002"),
        new Account("S20240001", "STUDENT", "S20240001"),
        new Account("S20240002", "STUDENT", "S20240002"),
        new Account("S20240003", "STUDENT", "S20240003"),
        new Account("S20240004", "STUDENT", "S20240004")
    );
    private static int passed;
    private AccountBootstrap() { }

    private static void check(String name, boolean ok) {
        System.out.println((ok ? "[PASS] " : "[FAIL] ") + name);
        if (!ok) throw new IllegalStateException("Verification failed: " + name);
        passed++;
    }

    private static int count(Connection c, String sql) throws SQLException {
        try (Statement s = c.createStatement(); ResultSet r = s.executeQuery(sql)) {
            if (!r.next()) throw new SQLException("Missing count result.");
            return r.getInt(1);
        }
    }

    private static boolean initialState(Connection c) throws SQLException {
        return count(c, "SELECT COUNT(*) FROM user_account") == 0
            && count(c, "SELECT COUNT(*) FROM permission_info") == 0
            && count(c, "SELECT COUNT(*) FROM role_permission") == 0
            && count(c, "SELECT COUNT(*) FROM role_info") == 3
            && count(c, "SELECT COUNT(*) FROM role_info WHERE role_id=account_type "
                + "AND role_id IN ('ADMINISTRATOR','TEACHER','STUDENT')") == 3;
    }

    private static void expectError(Connection c, String name, String sql, int expected)
            throws SQLException {
        Savepoint point = c.setSavepoint();
        int actual = 0;
        try (Statement s = c.createStatement()) {
            s.executeUpdate(sql);
        } catch (SQLException e) {
            actual = e.getErrorCode();
        } finally {
            c.rollback(point);
            c.releaseSavepoint(point);
        }
        check(name + " [Expected: " + expected + ", Actual: " + actual + "]", actual == expected);
    }

    private static void insertPermissions(Connection c) throws SQLException {
        try (PreparedStatement p = c.prepareStatement(
                "INSERT INTO permission_info(permission_id, permission_name) VALUES (?,?)")) {
            for (var entry : PermissionCatalog.permissions().entrySet()) {
                p.setString(1, entry.getKey());
                p.setString(2, entry.getValue());
                p.executeUpdate();
            }
        }
        try (PreparedStatement p = c.prepareStatement(
                "INSERT INTO role_permission(role_id, permission_id) VALUES (?,?)")) {
            for (var entry : PermissionCatalog.ROLE_PERMISSIONS.entrySet()) {
                for (String permission : entry.getValue()) {
                    p.setString(1, entry.getKey());
                    p.setString(2, permission);
                    p.executeUpdate();
                }
            }
        }
    }

    private static void insertAccounts(Connection c, List<char[]> passwords) throws SQLException {
        String sql = "INSERT INTO user_account(username,password_hash,role_id,account_type," +
                "student_id,teacher_id,administrator_id,enabled) VALUES (?,?,?,?,?,?,?,1)";
        try (PreparedStatement p = c.prepareStatement(sql)) {
            for (int i = 0; i < ACCOUNTS.size(); i++) {
                Account a = ACCOUNTS.get(i);
                p.setString(1, a.username());
                p.setString(2, PasswordUtil.hashPassword(passwords.get(i)));
                p.setString(3, a.role());
                p.setString(4, a.role());
                p.setString(5, a.role().equals("STUDENT") ? a.owner() : null);
                p.setString(6, a.role().equals("TEACHER") ? a.owner() : null);
                p.setString(7, a.role().equals("ADMINISTRATOR") ? a.owner() : null);
                p.executeUpdate();
            }
        }
    }

    private static boolean exactPermissions(Connection c) throws SQLException {
        Set<String> ids = new HashSet<>();
        try (Statement s = c.createStatement(); ResultSet r = s.executeQuery(
                "SELECT permission_id FROM permission_info")) {
            while (r.next()) ids.add(r.getString(1));
        }
        return ids.equals(PermissionCatalog.permissions().keySet());
    }

    private static boolean exactMappings(Connection c) throws SQLException {
        Map<String, Set<String>> actual = new HashMap<>();
        try (Statement s = c.createStatement(); ResultSet r = s.executeQuery(
                "SELECT role_id, permission_id FROM role_permission")) {
            while (r.next()) actual.computeIfAbsent(r.getString(1), k -> new HashSet<>()).add(r.getString(2));
        }
        Map<String, Set<String>> expected = new HashMap<>();
        PermissionCatalog.ROLE_PERMISSIONS.forEach((k, v) -> expected.put(k, new HashSet<>(v)));
        return actual.equals(expected);
    }

    private static boolean verifyAccounts(Connection c, List<char[]> passwords) throws SQLException {
        Set<String> hashes = new HashSet<>();
        String sql = "SELECT password_hash,role_id,account_type,student_id,teacher_id,administrator_id,enabled " +
                "FROM user_account WHERE username=?";
        try (PreparedStatement p = c.prepareStatement(sql)) {
            for (int i = 0; i < ACCOUNTS.size(); i++) {
                Account a = ACCOUNTS.get(i);
                p.setString(1, a.username());
                try (ResultSet r = p.executeQuery()) {
                    if (!r.next()) return false;
                    String hash = r.getString(1);
                    if (!a.role().equals(r.getString(2)) || !a.role().equals(r.getString(3))
                            || !Objects.equals(a.role().equals("STUDENT") ? a.owner() : null, r.getString(4))
                            || !Objects.equals(a.role().equals("TEACHER") ? a.owner() : null, r.getString(5))
                            || !Objects.equals(a.role().equals("ADMINISTRATOR") ? a.owner() : null, r.getString(6))
                            || r.getInt(7) != 1 || !hashes.add(hash)
                            || !PasswordUtil.verifyPassword(passwords.get(i), hash)
                            || PasswordUtil.verifyPassword(passwords.get((i + 1) % ACCOUNTS.size()), hash)
                            || r.next()) return false;
                }
            }
        }
        return count(c, "SELECT COUNT(*) FROM user_account") == ACCOUNTS.size();
    }

    public static void main(String[] args) {
        List<char[]> passwords = new ArrayList<>();
        try {
            for (int i = 1; i <= ACCOUNTS.size(); i++) {
                String value = System.getenv("SIMS_BOOTSTRAP_PASSWORD_" + i);
                if (value == null || value.codePointCount(0, value.length()) < 15 || value.length() > 128
                        || value.isBlank()) throw new IllegalArgumentException("Invalid account password input.");
                char[] password = value.toCharArray();
                if (passwords.stream().anyMatch(existing -> Arrays.equals(existing, password))) {
                    Arrays.fill(password, '\0');
                    throw new IllegalArgumentException("Account passwords must be distinct.");
                }
                passwords.add(password);
            }
            try (Connection c = DatabaseConnection.getConnection()) {
                c.setAutoCommit(false);
                try {
                    check("Initial access-control state", initialState(c));
                    insertPermissions(c);
                    insertAccounts(c, passwords);
                    check("Permission catalog (24)", exactPermissions(c) && PermissionCatalog.permissions().size() == 24);
                    check("Role mappings (28)", exactMappings(c) && count(c, "SELECT COUNT(*) FROM role_permission") == 28);
                    check("Account ownership and password verification (7)", verifyAccounts(c, passwords));
                    check("Role account distribution", count(c, "SELECT COUNT(*) FROM user_account WHERE account_type='ADMINISTRATOR'") == 1
                        && count(c, "SELECT COUNT(*) FROM user_account WHERE account_type='TEACHER'") == 2
                        && count(c, "SELECT COUNT(*) FROM user_account WHERE account_type='STUDENT'") == 4);
                    expectError(c, "Invalid account enabled flag", "UPDATE user_account SET enabled=2 WHERE username='admin'", 3819);
                    expectError(c, "Invalid account owner", "UPDATE user_account SET student_id=NULL WHERE username='S20240001'", 3819);
                    expectError(c, "Role type mismatch", "UPDATE user_account SET role_id='TEACHER' WHERE username='S20240001'", 1452);
                    expectError(c, "Duplicate username", "UPDATE user_account SET username='S20240001' WHERE username='S20240002'", 1062);
                    expectError(c, "Duplicate student account", "UPDATE user_account SET student_id='S20240001' WHERE username='S20240002'", 1062);
                    check("Account data preserved after constraint tests", verifyAccounts(c, passwords));
                    c.commit();
                    System.out.println("Initialization transaction committed.");
                } catch (Exception e) {
                    c.rollback();
                    throw e;
                }
            }
            try (Connection c = DatabaseConnection.getConnection()) {
                check("Committed access-control data", exactPermissions(c) && exactMappings(c) && verifyAccounts(c, passwords));
            }
            System.out.println("Accounts: 7");
            System.out.println("Permissions: 24");
            System.out.println("Role Permission Mappings: 28");
            System.out.println("Total Tests: 12");
            System.out.println("Passed: " + passed);
            System.out.println("Failed: 0");
            System.out.println("OVERALL RESULT: " + (passed == 12 ? "PASS" : "FAIL"));
            if (passed != 12) System.exit(1);
        } catch (SQLException e) {
            System.err.println("Database operation failed. SQL State: " + e.getSQLState() + ", Error Code: " + e.getErrorCode());
            System.exit(1);
        } catch (IllegalArgumentException | IllegalStateException e) {
            System.err.println(e.getMessage());
            System.exit(1);
        } finally {
            passwords.forEach(p -> Arrays.fill(p, '\0'));
        }
    }
}
