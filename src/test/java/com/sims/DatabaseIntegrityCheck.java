package com.sims;

import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Savepoint;
import java.sql.Statement;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

import com.sims.util.DatabaseConnection;

/**
 * Verifies database constraints, transaction behavior,
 * and preservation of application data.
 */
public final class DatabaseIntegrityCheck {

    private static final int EXPECTED_TESTS = 29;
    private static final int EXPECTED_RECORDS = 49;

    private static int totalTests;
    private static int passedTests;

    private static final String[] TABLES = {
        "administrator_info",
        "book_info",
        "class_info",
        "college_info",
        "course_info",
        "dormitory_info",
        "grade_info",
        "lesson_info",
        "major_info",
        "moral_indicator_info",
        "moral_info",
        "permission_info",
        "role_info",
        "role_permission",
        "scholarship_info",
        "status_info",
        "student_info",
        "student_moral_record",
        "teacher_info",
        "tuition_info",
        "user_account"
    };

    private DatabaseIntegrityCheck() {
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

    private static int execute(Connection connection, String sql)
            throws SQLException {

        try (Statement statement = connection.createStatement()) {
            return statement.executeUpdate(sql);
        }
    }

    private static int queryInt(Connection connection, String sql)
            throws SQLException {

        try (Statement statement = connection.createStatement();
             ResultSet resultSet = statement.executeQuery(sql)) {

            if (!resultSet.next()) {
                throw new SQLException("Query returned no results.");
            }

            return resultSet.getInt(1);
        }
    }

    /**
     * Captures all table rows without relying on their physical order.
     */
    private static Map<String, Map<List<String>, Integer>> snapshot()
            throws SQLException {

        Map<String, Map<List<String>, Integer>> data =
                new HashMap<>();

        try (Connection connection = DatabaseConnection.getConnection()) {

            connection.setTransactionIsolation(
                    Connection.TRANSACTION_REPEATABLE_READ);

            connection.setReadOnly(true);
            connection.setAutoCommit(false);

            for (String table : TABLES) {

                Map<List<String>, Integer> rows = new HashMap<>();

                try (Statement statement = connection.createStatement();
                     ResultSet resultSet = statement.executeQuery(
                             "SELECT * FROM " + table)) {

                    int columns =
                            resultSet.getMetaData().getColumnCount();

                    while (resultSet.next()) {

                        List<String> row = new ArrayList<>();

                        for (int index = 1; index <= columns; index++) {
                            row.add(resultSet.getString(index));
                        }

                        rows.merge(row, 1, Integer::sum);
                    }
                }

                data.put(table, rows);
            }

            connection.rollback();
        }

        return data;
    }

    private static int countRecords(
            Map<String, Map<List<String>, Integer>> data) {

        return data.values()
                .stream()
                .flatMap(rows -> rows.values().stream())
                .mapToInt(Integer::intValue)
                .sum();
    }

    /**
     * Executes an invalid operation and verifies the exact error code.
     * All changes are reverted to the original savepoint.
     */
    private static void expectError(
            Connection connection,
            String name,
            String sql,
            int expectedError)
            throws SQLException {

        Savepoint savepoint = connection.setSavepoint();

        boolean passed = false;
        int actualError = 0;

        try {

            execute(connection, sql);

        } catch (SQLException exception) {

            actualError = exception.getErrorCode();

            passed = actualError == expectedError;

        } finally {

            connection.rollback(savepoint);
            connection.releaseSavepoint(savepoint);
        }

        check(
                name
                + " [Expected: " + expectedError
                + ", Actual: " + actualError + "]",
                passed);
    }

    private static void verifyConstraints(Connection connection)
            throws SQLException {

        System.out.println();
        System.out.println("========== Primary Key Constraints ==========");

        expectError(
                connection,
                "Duplicate College Primary Key",
                "INSERT INTO college_info "
                + "(college_id, college_name) "
                + "VALUES ('CO001', 'Duplicate College')",
                1062);

        expectError(
                connection,
                "Duplicate Grade Composite Key",
                "INSERT INTO grade_info "
                + "(student_id, course_id, score) "
                + "VALUES ('S20240001', 'C0000001', 80.00)",
                1062);

        System.out.println();
        System.out.println("========== Unique Constraints ==========");

        expectError(
                connection,
                "Duplicate Dormitory Room",
                "INSERT INTO dormitory_info "
                + "(dormitory_id, building_number, room_number) "
                + "VALUES ('X0001', 'A', '101')",
                1062);

        expectError(
                connection,
                "Duplicate Student Tuition Record",
                "INSERT INTO tuition_info "
                + "(tuition_id, student_id, amount, payment_date) "
                + "VALUES ('TEST_TUITION', 'S20240001', "
                + "100.00, '2025-01-01')",
                1062);

        System.out.println();
        System.out.println("========== NOT NULL Constraints ==========");

        expectError(
                connection,
                "Required College Name",
                "UPDATE college_info "
                + "SET college_name = NULL "
                + "WHERE college_id = 'CO001'",
                1048);

        System.out.println();
        System.out.println("========== Foreign Key Constraints ==========");

        expectError(
                connection,
                "Invalid Textbook Reference",
                "UPDATE course_info "
                + "SET book_id = 'MISSING_BOOK' "
                + "WHERE course_id = 'C0000001'",
                1452);

        expectError(
                connection,
                "Student Class Consistency",
                "UPDATE student_info "
                + "SET class_id = 'CL0002' "
                + "WHERE student_id = 'S20240001'",
                1452);

        expectError(
                connection,
                "Class Major College Consistency",
                "UPDATE class_info "
                + "SET college_id = 'CO002' "
                + "WHERE class_id = 'CL0001'",
                1452);

        expectError(
                connection,
                "Referenced College Deletion",
                "DELETE FROM college_info "
                + "WHERE college_id = 'CO001'",
                1451);

        System.out.println();
        System.out.println("========== Check Constraints ==========");

        expectError(
                connection,
                "Negative Textbook Price",
                "UPDATE book_info SET price = -1 "
                + "WHERE book_id = 'B0001'",
                3819);

        expectError(
                connection,
                "Invalid Textbook Page Count",
                "UPDATE book_info SET page_count = 0 "
                + "WHERE book_id = 'B0001'",
                3819);

        expectError(
                connection,
                "Invalid Course Period",
                "UPDATE course_info SET period = 0 "
                + "WHERE course_id = 'C0000001'",
                3819);

        expectError(
                connection,
                "Invalid Dormitory Area",
                "UPDATE dormitory_info SET dormitory_area = 0 "
                + "WHERE dormitory_id = 'D0001'",
                3819);

        expectError(
                connection,
                "Grade Below Minimum",
                "UPDATE grade_info SET score = -1 "
                + "WHERE student_id = 'S20240001' "
                + "AND course_id = 'C0000001'",
                3819);

        expectError(
                connection,
                "Grade Above Maximum",
                "UPDATE grade_info SET score = 101 "
                + "WHERE student_id = 'S20240001' "
                + "AND course_id = 'C0000001'",
                3819);

        expectError(
                connection,
                "Invalid Moral Category Maximum",
                "UPDATE moral_info SET moral_sum = 0 "
                + "WHERE moral_id = 'M0001'",
                3819);

        expectError(
                connection,
                "Invalid Moral Indicator Maximum",
                "UPDATE moral_indicator_info SET max_score = 0 "
                + "WHERE moral_indicator_id = 'MI0001'",
                3819);

        expectError(
                connection,
                "Invalid Study Year",
                "UPDATE student_moral_record SET study_year = 5 "
                + "WHERE student_id = 'S20240001'",
                3819);

        expectError(
                connection,
                "Invalid Semester",
                "UPDATE student_moral_record SET semester = 3 "
                + "WHERE student_id = 'S20240001'",
                3819);

        expectError(
                connection,
                "Invalid Moral Score",
                "UPDATE student_moral_record SET score = 101 "
                + "WHERE student_id = 'S20240001'",
                3819);

        expectError(
                connection,
                "Invalid Enrollment Date Sequence",
                "UPDATE status_info "
                + "SET graduation_date = '2020-01-01' "
                + "WHERE status_id = 'ST0001'",
                3819);

        expectError(
                connection,
                "Negative Tuition Amount",
                "UPDATE tuition_info SET amount = -1 "
                + "WHERE tuition_id = 'TU0001'",
                3819);

        expectError(
                connection,
                "Negative Scholarship Amount",
                "UPDATE scholarship_info SET amount = -1 "
                + "WHERE scholarship_id = 'SC0001'",
                3819);

        expectError(
                connection,
                "Invalid Role Account Type",
                "UPDATE role_info SET account_type = 'INVALID' "
                + "WHERE role_id = 'STUDENT'",
                3819);
    }

    private static void verifyBoundaries(Connection connection)
            throws SQLException {

        Savepoint savepoint = connection.setSavepoint();

        boolean passed;

        try {

            int minimumUpdated = execute(
                    connection,
                    "UPDATE grade_info SET score = 0 "
                    + "WHERE student_id = 'S20240001' "
                    + "AND course_id = 'C0000001'");

            int maximumUpdated = execute(
                    connection,
                    "UPDATE grade_info SET score = 100 "
                    + "WHERE student_id = 'S20240002' "
                    + "AND course_id = 'C0000001'");

            int validRecords = queryInt(
                    connection,
                    "SELECT COUNT(*) FROM grade_info "
                    + "WHERE (student_id = 'S20240001' AND score = 0) "
                    + "OR (student_id = 'S20240002' AND score = 100)");

            passed = minimumUpdated == 1
                    && maximumUpdated == 1
                    && validRecords == 2;

        } finally {

            connection.rollback(savepoint);
            connection.releaseSavepoint(savepoint);
        }

        check("Valid Grade Boundary Values", passed);
    }

    private static void verifySavepoint(Connection connection)
            throws SQLException {

        Savepoint savepoint = connection.setSavepoint();

        int updated;

        try {

            updated = execute(
                    connection,
                    "UPDATE grade_info SET score = 99 "
                    + "WHERE student_id = 'S20240001' "
                    + "AND course_id = 'C0000001'");

        } finally {

            connection.rollback(savepoint);
            connection.releaseSavepoint(savepoint);
        }

        int restored = queryInt(
                connection,
                "SELECT COUNT(*) FROM grade_info "
                + "WHERE student_id = 'S20240001' "
                + "AND course_id = 'C0000001' "
                + "AND score = 92.00");

        check("Savepoint Rollback", updated == 1 && restored == 1);
    }

    private static void verifyAtomicity() throws SQLException {

        boolean inserted = false;
        boolean expectedFailure = false;

        String testRole = "TEST_ATOMICITY";

        try (Connection connection = DatabaseConnection.getConnection()) {

            connection.setAutoCommit(false);

            try {

                inserted = execute(
                        connection,
                        "INSERT INTO role_info "
                        + "(role_id, role_name, account_type) "
                        + "VALUES ('" + testRole
                        + "', 'Transaction Test', 'STUDENT')") == 1;

                try {

                    execute(
                            connection,
                            "INSERT INTO role_info "
                            + "(role_id, role_name, account_type) "
                            + "VALUES ('" + testRole
                            + "', 'Duplicate Test', 'STUDENT')");

                } catch (SQLException exception) {

                    expectedFailure = exception.getErrorCode() == 1062;
                }

            } finally {

                connection.rollback();
            }
        }

        try (Connection connection = DatabaseConnection.getConnection()) {

            int remaining = queryInt(
                    connection,
                    "SELECT COUNT(*) FROM role_info "
                    + "WHERE role_id = 'TEST_ATOMICITY'");

            check(
                    "Transaction Atomicity",
                    inserted && expectedFailure && remaining == 0);
        }
    }

    public static void main(String[] args) {

        System.out.println("========================================");
        System.out.println("Database Integrity Verification");
        System.out.println("========================================");

        try {

            Map<String, Map<List<String>, Integer>> before =
                    snapshot();

            int initialRecords = countRecords(before);

            System.out.println("Initial Tables: " + before.size());
            System.out.println("Initial Records: " + initialRecords);

            boolean validInitialState =
                    before.size() == 21
                    && initialRecords == EXPECTED_RECORDS;

            check("Initial Data Verification", validInitialState);

            if (!validInitialState) {
                throw new SQLException("Unexpected initial data state.");
            }

            try (Connection connection =
                         DatabaseConnection.getConnection()) {

                connection.setAutoCommit(false);

                try {

                    verifyConstraints(connection);

                    System.out.println();
                    System.out.println(
                            "========== Transaction Tests ==========");

                    verifyBoundaries(connection);
                    verifySavepoint(connection);

                } finally {

                    connection.rollback();
                }
            }

            verifyAtomicity();

            Map<String, Map<List<String>, Integer>> after =
                    snapshot();

            System.out.println();
            System.out.println("Final Tables: " + after.size());
            System.out.println("Final Records: " + countRecords(after));

            check(
                    "Complete Data Preservation",
                    before.equals(after));

        } catch (SQLException exception) {

            System.err.println("Database integrity verification failed.");
            System.err.println("SQL State: " + exception.getSQLState());
            System.err.println("Error Code: " + exception.getErrorCode());
            System.err.println("Message: " + exception.getMessage());

            System.exit(1);
        }

        int failedTests = totalTests - passedTests;

        double passRate = totalTests == 0
                ? 0.0
                : passedTests * 100.0 / totalTests;

        boolean success =
                totalTests == EXPECTED_TESTS
                && failedTests == 0;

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

        System.out.println(
                "OVERALL RESULT: " + (success ? "PASS" : "FAIL"));

        if (!success) {
            System.exit(1);
        }
    }
}
