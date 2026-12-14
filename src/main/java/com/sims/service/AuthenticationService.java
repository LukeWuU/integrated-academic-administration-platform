package com.sims.service;

import com.sims.dao.UserAccountDao;
import com.sims.model.AuthenticatedUser;
import com.sims.util.DatabaseConnection;
import com.sims.util.PasswordUtil;
import java.security.SecureRandom;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.Arrays;
import java.util.Optional;

/** Authenticates application accounts using their stored password hashes. */
public final class AuthenticationService {
    private static final String DUMMY_HASH = createDummyHash();
    private final UserAccountDao accountDao = new UserAccountDao();

    private static String createDummyHash() {
        char[] value = new char[32];
        SecureRandom random = new SecureRandom();
        for (int i = 0; i < value.length; i++) {
            value[i] = (char) ('!' + random.nextInt(94));
        }
        try {
            return PasswordUtil.hashPassword(value);
        } finally {
            Arrays.fill(value, '\0');
        }
    }

    private static boolean validInput(String username, char[] password) {
        return username != null && !username.isBlank() && username.length() <= 50
            && password != null && password.length > 0 && password.length <= 1024;
    }

    /** Returns an empty result for invalid credentials, not a reason for rejection. */
    public Optional<AuthenticatedUser> authenticate(String username, char[] password)
            throws SQLException {
        return authenticateAccount(username, password).map(UserAccountDao.Account::user);
    }

    /** Returns the exact verified credential version for session establishment. */
    public Optional<UserAccountDao.Account> authenticateAccount(String username, char[] password)
            throws SQLException {
        if (!validInput(username, password)) return Optional.empty();
        try (Connection connection = DatabaseConnection.getConnection()) {
            return verify(connection, username, password);
        }
    }

    // Accepts an existing transaction for integration testing.
    Optional<AuthenticatedUser> authenticate(Connection connection, String username,
            char[] password) throws SQLException {
        return verify(connection, username, password).map(UserAccountDao.Account::user);
    }

    private Optional<UserAccountDao.Account> verify(Connection connection, String username,
            char[] password) throws SQLException {
        if (!validInput(username, password)) return Optional.empty();
        Optional<UserAccountDao.Account> found = accountDao.findByUsername(connection, username);
        if (found.isEmpty()) {
            PasswordUtil.verifyPassword(password, DUMMY_HASH);
            return Optional.empty();
        }
        UserAccountDao.Account account = found.get();
        boolean valid = PasswordUtil.verifyPassword(password, account.passwordHash());
        return valid && account.enabled() ? Optional.of(account) : Optional.empty();
    }
}
