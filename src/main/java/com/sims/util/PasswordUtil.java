package com.sims.util;

import java.security.GeneralSecurityException;
import java.security.MessageDigest;
import java.security.SecureRandom;

import java.util.Arrays;
import java.util.Base64;

import javax.crypto.SecretKeyFactory;
import javax.crypto.spec.PBEKeySpec;

/**
 * Provides secure password hashing and verification.
 *
 * Passwords are derived using PBKDF2 with HMAC-SHA256
 * and a unique cryptographically secure random salt.
 */
public final class PasswordUtil {

    private static final String ALGORITHM =
            "PBKDF2WithHmacSHA256";

    private static final String HASH_IDENTIFIER =
            "pbkdf2-sha256";

    private static final int ITERATIONS = 600_000;

    private static final int SALT_LENGTH = 16;

    private static final int KEY_LENGTH = 256;

    private static final int MAX_PASSWORD_LENGTH = 1024;

    private static final SecureRandom RANDOM =
            new SecureRandom();

    private PasswordUtil() {
    }

    /**
     * Generates a salted password hash.
     *
     * @param password the original password
     * @return the encoded password hash
     */
    public static String hashPassword(char[] password) {

        validatePassword(password);

        byte[] salt = new byte[SALT_LENGTH];

        RANDOM.nextBytes(salt);

        byte[] hash = deriveKey(password, salt);

        try {

            return HASH_IDENTIFIER
                    + "$" + ITERATIONS
                    + "$" + Base64.getEncoder().encodeToString(salt)
                    + "$" + Base64.getEncoder().encodeToString(hash);

        } finally {

            Arrays.fill(hash, (byte) 0);
            Arrays.fill(salt, (byte) 0);
        }
    }

    /**
     * Verifies a password against a previously stored hash.
     *
     * @param password the password supplied by the user
     * @param storedHash the encoded password hash
     * @return true if the password is correct
     */
    public static boolean verifyPassword(
            char[] password,
            String storedHash) {

        if (password == null
                || password.length == 0
                || password.length > MAX_PASSWORD_LENGTH
                || storedHash == null
                || storedHash.length() > 255) {

            return false;
        }

        String[] parts = storedHash.split("\\$", -1);

        if (parts.length != 4
                || !HASH_IDENTIFIER.equals(parts[0])
                || !Integer.toString(ITERATIONS).equals(parts[1])) {

            return false;
        }

        byte[] salt = null;
        byte[] expectedHash = null;
        byte[] actualHash = null;

        try {

            salt = Base64.getDecoder().decode(parts[2]);

            expectedHash =
                    Base64.getDecoder().decode(parts[3]);

            if (salt.length != SALT_LENGTH
                    || expectedHash.length != KEY_LENGTH / 8) {

                return false;
            }

            actualHash = deriveKey(password, salt);

            return MessageDigest.isEqual(
                    expectedHash,
                    actualHash);

        } catch (IllegalArgumentException exception) {

            return false;

        } finally {

            if (salt != null) {
                Arrays.fill(salt, (byte) 0);
            }

            if (expectedHash != null) {
                Arrays.fill(expectedHash, (byte) 0);
            }

            if (actualHash != null) {
                Arrays.fill(actualHash, (byte) 0);
            }
        }
    }

    /**
     * Validates the input accepted by the password utility.
     */
    private static void validatePassword(char[] password) {

        if (password == null
                || password.length == 0
                || password.length > MAX_PASSWORD_LENGTH) {

            throw new IllegalArgumentException(
                    "Invalid password length.");
        }
    }

    /**
     * Derives a cryptographic key from a password and salt.
     */
    private static byte[] deriveKey(
            char[] password,
            byte[] salt) {

        PBEKeySpec specification = new PBEKeySpec(
                password,
                salt,
                ITERATIONS,
                KEY_LENGTH);

        try {

            SecretKeyFactory factory =
                    SecretKeyFactory.getInstance(ALGORITHM);

            return factory.generateSecret(
                    specification).getEncoded();

        } catch (GeneralSecurityException exception) {

            throw new IllegalStateException(
                    "Password derivation failed.",
                    exception);

        } finally {

            specification.clearPassword();
        }
    }
}
