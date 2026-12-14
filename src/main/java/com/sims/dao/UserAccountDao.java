package com.sims.dao;

import com.sims.model.AuthenticatedUser;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.HashSet;
import java.util.Optional;
import java.util.Set;

/** Reads account credentials and role permissions in a single query. */
public final class UserAccountDao {

    private static final String FIND_ACCOUNT = """
        SELECT a.account_id, a.username, a.password_hash, a.role_id,
               a.account_type, a.enabled,
               CASE a.account_type
                   WHEN 'STUDENT' THEN s.student_id
                   WHEN 'TEACHER' THEN t.teacher_id
                   WHEN 'ADMINISTRATOR' THEN ad.administrator_id
               END AS owner_id,
               CASE a.account_type
                   WHEN 'STUDENT' THEN s.student_name
                   WHEN 'TEACHER' THEN t.teacher_name
                   WHEN 'ADMINISTRATOR' THEN ad.administrator_name
               END AS display_name,
               rp.permission_id
        FROM user_account a
        JOIN role_info r ON r.role_id = a.role_id AND r.account_type = a.account_type
        LEFT JOIN student_info s ON s.student_id = a.student_id
        LEFT JOIN teacher_info t ON t.teacher_id = a.teacher_id
        LEFT JOIN administrator_info ad ON ad.administrator_id = a.administrator_id
        LEFT JOIN role_permission rp ON rp.role_id = a.role_id
        WHERE a.username = ?
        """;

    /** Internal credential result; never use it as a session attribute. */
    public record Account(AuthenticatedUser user, String passwordHash, boolean enabled) {
        @Override
        public String toString() { return "Account[credentials omitted]"; }
    }

    public Optional<Account> findByUsername(Connection connection, String username)
            throws SQLException {
        try (PreparedStatement statement = connection.prepareStatement(FIND_ACCOUNT)) {
            statement.setString(1, username);
            try (ResultSet result = statement.executeQuery()) {
                if (!result.next() || !username.equals(result.getString("username"))) {
                    return Optional.empty();
                }
                long id = result.getLong("account_id");
                String role = result.getString("role_id");
                String type = result.getString("account_type");
                String owner = result.getString("owner_id");
                String displayName = result.getString("display_name");
                String hash = result.getString("password_hash");
                boolean enabled = result.getInt("enabled") == 1;
                if (owner == null || displayName == null) {
                    throw new SQLException("Account owner is missing.");
                }
                Set<String> permissions = new HashSet<>();
                do {
                    String permission = result.getString("permission_id");
                    if (permission != null) permissions.add(permission);
                } while (result.next());
                return Optional.of(new Account(new AuthenticatedUser(id, username,
                        role, type, owner, displayName, permissions), hash, enabled));
            }
        }
    }
}
