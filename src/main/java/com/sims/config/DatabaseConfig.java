package com.sims.config;

/**
 * Defines the database connection configuration.
 * Database credentials are obtained from the runtime environment.
 */
public final class DatabaseConfig {

    private static final String DATABASE_URL =
            "jdbc:mysql://127.0.0.1:3306/sims"
            + "?sslMode=REQUIRED"
            + "&connectTimeout=5000"
            + "&socketTimeout=10000"
            + "&connectionTimeZone=UTC";

    private static final String DATABASE_USERNAME = "sims_app";

    private static final String PASSWORD_VARIABLE = "SIMS_DB_PASSWORD";

    private DatabaseConfig() {
    }

    public static String getUrl() {
        return DATABASE_URL;
    }

    public static String getUsername() {
        return DATABASE_USERNAME;
    }

    public static String getPassword() {

        String password = System.getenv(PASSWORD_VARIABLE);

        if (password == null || password.isEmpty()) {
            throw new IllegalStateException(
                    "Database password environment variable is missing: "
                    + PASSWORD_VARIABLE);
        }

        return password;
    }
}
