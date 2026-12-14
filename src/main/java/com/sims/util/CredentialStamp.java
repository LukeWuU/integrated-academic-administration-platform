package com.sims.util;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Base64;

/** Identifies a credential version without placing its password hash in a session. */
public final class CredentialStamp {
    public static final String SESSION_ATTRIBUTE = "credentialStamp";
    private CredentialStamp() { }
    public static String of(String hash) {
        try {
            return Base64.getEncoder().encodeToString(MessageDigest.getInstance("SHA-256")
                    .digest(hash.getBytes(StandardCharsets.US_ASCII)));
        } catch (NoSuchAlgorithmException ex) {
            throw new IllegalStateException("Credential version unavailable.", ex);
        }
    }
}
