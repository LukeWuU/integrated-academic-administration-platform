package com.sims;

import java.security.SecureRandom;

import java.util.Arrays;
import java.util.Base64;
import java.util.Locale;

import com.sims.util.PasswordUtil;

/**
 * Verifies password hashing, salt generation,
 * input handling, and password authentication.
 */
public final class PasswordSecurityCheck {

    private static final int EXPECTED_TESTS = 12;

    private static int totalTests;

    private static int passedTests;

    private PasswordSecurityCheck() {
    }

    private static void check(
            String name,
            boolean passed) {

        totalTests++;

        if (passed) {

            passedTests++;

            System.out.println("[PASS] " + name);

        } else {

            System.out.println("[FAIL] " + name);
        }
    }

    private static char[] generateTestPassword() {

        byte[] randomBytes = new byte[24];

        new SecureRandom().nextBytes(randomBytes);

        try {

            return Base64.getEncoder()
                    .encodeToString(randomBytes)
                    .toCharArray();

        } finally {

            Arrays.fill(randomBytes, (byte) 0);
        }
    }

    public static void main(String[] args) {

        System.out.println("========================================");
        System.out.println("Password Security Verification");
        System.out.println("========================================");

        System.out.println("Algorithm: PBKDF2WithHmacSHA256");
        System.out.println("Iterations: 600000");
        System.out.println("Salt Length: 128 bits");
        System.out.println("Derived Key Length: 256 bits");

        char[] password = generateTestPassword();

        char[] incorrectPassword = password.clone();

        incorrectPassword[0] =
                incorrectPassword[0] == 'A' ? 'B' : 'A';

        char[] unicodePassword = {
            'T', 'e', 's', 't',
            '\u00E9', '\u5B66', '\u751F',
            '1', '2', '3', '!'
        };

        try {

            long hashStart = System.nanoTime();

            String firstHash =
                    PasswordUtil.hashPassword(password);

            double hashTime =
                    (System.nanoTime() - hashStart)
                    / 1_000_000.0;

            String secondHash =
                    PasswordUtil.hashPassword(password);

            long verificationStart = System.nanoTime();

            boolean correctPassword =
                    PasswordUtil.verifyPassword(
                            password,
                            firstHash);

            double verificationTime =
                    (System.nanoTime() - verificationStart)
                    / 1_000_000.0;

            System.out.printf(
                    Locale.US,
                    "Hash Generation Time: %.3f ms%n",
                    hashTime);

            System.out.printf(
                    Locale.US,
                    "Password Verification Time: %.3f ms%n",
                    verificationTime);

            System.out.println(
                    "Encoded Hash Length: "
                    + firstHash.length());

            System.out.println();

            check(
                    "Correct Password Verification",
                    correctPassword);

            check(
                    "Incorrect Password Rejection",
                    !PasswordUtil.verifyPassword(
                            incorrectPassword,
                            firstHash));

            check(
                    "Unique Password Hashes",
                    !firstHash.equals(secondHash));

            String[] firstParts =
                    firstHash.split("\\$", -1);

            String[] secondParts =
                    secondHash.split("\\$", -1);

            check(
                    "Unique Random Salts",
                    firstParts.length == 4
                    && secondParts.length == 4
                    && !firstParts[2].equals(secondParts[2]));

            check(
                    "Independent Hash Verification",
                    PasswordUtil.verifyPassword(
                            password,
                            secondHash));

            check(
                    "Password Hash Storage Compatibility",
                    firstHash.length() <= 255
                    && firstHash.startsWith(
                            "pbkdf2-sha256$600000$"));

            check(
                    "Malformed Hash Rejection",
                    !PasswordUtil.verifyPassword(
                            password,
                            "invalid-hash"));

            check(
                    "Null Hash Rejection",
                    !PasswordUtil.verifyPassword(
                            password,
                            null));

            check(
                    "Null Password Rejection",
                    !PasswordUtil.verifyPassword(
                            null,
                            firstHash));

            boolean emptyPasswordRejected = false;

            try {

                PasswordUtil.hashPassword(new char[0]);

            } catch (IllegalArgumentException exception) {

                emptyPasswordRejected = true;
            }

            check(
                    "Empty Password Rejection",
                    emptyPasswordRejected);

            String alteredHash = firstHash.replace(
                    "$600000$",
                    "$1$");

            check(
                    "Invalid Iteration Count Rejection",
                    !PasswordUtil.verifyPassword(
                            password,
                            alteredHash));

            String unicodeHash =
                    PasswordUtil.hashPassword(unicodePassword);

            check(
                    "Unicode Password Support",
                    PasswordUtil.verifyPassword(
                            unicodePassword,
                            unicodeHash));

        } finally {

            Arrays.fill(password, '\0');

            Arrays.fill(incorrectPassword, '\0');

            Arrays.fill(unicodePassword, '\0');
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
                "OVERALL RESULT: "
                + (success ? "PASS" : "FAIL"));

        if (!success) {
            System.exit(1);
        }
    }
}
