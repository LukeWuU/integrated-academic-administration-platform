package com.sims;

import java.sql.Connection;
import java.sql.DatabaseMetaData;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.Locale;

import com.sims.util.DatabaseConnection;

/**
 * Verifies database connectivity and JDBC runtime behavior.
 */
public final class DatabaseConnectionCheck {

    private static int totalTests = 0;
    private static int passedTests = 0;

    private DatabaseConnectionCheck() {
    }

    private static void check(String name, boolean passed) {

        totalTests++;

        if (passed) {
            passedTests++;
            System.out.println("[PASS] " + name);
        } else {
            System.out.println("[FAIL] " + name);
        }
    }

    public static void main(String[] args) {

        System.out.println("========================================");
        System.out.println("Database Connection Verification");
        System.out.println("========================================");

        long startTime = System.nanoTime();

        try (Connection connection = DatabaseConnection.getConnection()) {

            double connectionTime =
                    (System.nanoTime() - startTime) / 1_000_000.0;

            DatabaseMetaData metadata = connection.getMetaData();

            System.out.println(
                    "Database Product: " + metadata.getDatabaseProductName());

            System.out.println(
                    "Database Version: " + metadata.getDatabaseProductVersion());

            System.out.println(
                    "JDBC Driver: " + metadata.getDriverName());

            System.out.println(
                    "Driver Version: " + metadata.getDriverVersion());

            System.out.println(
                    "JDBC Version: " + metadata.getJDBCMajorVersion()
                    + "." + metadata.getJDBCMinorVersion());

            System.out.printf(
                    Locale.US,
                    "Connection Time: %.3f ms%n",
                    connectionTime);

            System.out.println();

            // Verify the active database connection
            check(
                    "Database Connection",
                    !connection.isClosed() && connection.isValid(5));

            // Verify the database server version
            check(
                    "Database Server Version",
                    metadata.getDatabaseProductVersion().startsWith("8.4."));

            // Verify the JDBC driver version
            check(
                    "JDBC Driver Version",
                    metadata.getDriverVersion().contains("26.10.0"));

            // Verify JDBC API compatibility
            check(
                    "JDBC API Version",
                    metadata.getJDBCMajorVersion() == 4
                    && metadata.getJDBCMinorVersion() >= 2);

            // Verify the authenticated account and selected database
            try (Statement statement = connection.createStatement();
                 ResultSet resultSet = statement.executeQuery(
                         "SELECT CURRENT_USER(), DATABASE()")) {

                if (resultSet.next()) {

                    String account = resultSet.getString(1);
                    String database = resultSet.getString(2);

                    System.out.println("Authenticated Account: " + account);
                    System.out.println("Current Database: " + database);

                    check(
                            "Application Account",
                            "sims_app@127.0.0.1".equals(account));

                    check(
                            "Database Selection",
                            "sims".equals(database));

                } else {
                    check("Application Account", false);
                    check("Database Selection", false);
                }
            }

            // Verify basic SQL execution
            try (Statement statement = connection.createStatement();
                 ResultSet resultSet = statement.executeQuery("SELECT 1")) {

                check(
                        "SQL Execution",
                        resultSet.next() && resultSet.getInt(1) == 1);
            }

            // Verify parameterized SQL execution and table accessibility
            String tableQuery =
                    "SELECT COUNT(*) FROM information_schema.TABLES "
                    + "WHERE TABLE_SCHEMA = ? AND TABLE_TYPE = ?";

            try (PreparedStatement statement =
                         connection.prepareStatement(tableQuery)) {

                statement.setString(1, "sims");
                statement.setString(2, "BASE TABLE");

                try (ResultSet resultSet = statement.executeQuery()) {

                    int tableCount =
                            resultSet.next() ? resultSet.getInt(1) : -1;

                    System.out.println("Accessible Tables: " + tableCount);

                    check("Prepared Statement Execution", tableCount >= 0);

                    check("Database Table Accessibility", tableCount == 21);
                }
            }

            // Verify encrypted database communication
            try (Statement statement = connection.createStatement();
                 ResultSet resultSet = statement.executeQuery(
                         "SHOW SESSION STATUS LIKE 'Ssl_cipher'")) {

                String cipher =
                        resultSet.next() ? resultSet.getString(2) : "";

                System.out.println("SSL Cipher: " + cipher);

                check(
                        "Encrypted Connection",
                        cipher != null && !cipher.isEmpty());
            }

        } catch (SQLException exception) {

            System.err.println("Database verification failed.");
            System.err.println("SQL State: " + exception.getSQLState());
            System.err.println("Error Code: " + exception.getErrorCode());

            System.exit(1);

        } catch (IllegalStateException exception) {

            System.err.println(exception.getMessage());

            System.exit(1);
        }

        // Verify that another connection can be established
        try (Connection connection = DatabaseConnection.getConnection()) {

            check("Connection Reopening", connection.isValid(5));

        } catch (SQLException exception) {

            check("Connection Reopening", false);
        }

        int failedTests = totalTests - passedTests;

        double passRate = totalTests == 0
                ? 0.0
                : passedTests * 100.0 / totalTests;

        System.out.println();
        System.out.println("========================================");
        System.out.println("Verification Summary");
        System.out.println("========================================");

        System.out.println("Total Tests: " + totalTests);
        System.out.println("Passed: " + passedTests);
        System.out.println("Failed: " + failedTests);

        System.out.printf(
                Locale.US,
                "Pass Rate: %.2f%%%n",
                passRate);

        boolean success = totalTests == 11 && failedTests == 0;

        System.out.println(
                "OVERALL RESULT: " + (success ? "PASS" : "FAIL"));

        if (!success) {
            System.exit(1);
        }
    }
}
