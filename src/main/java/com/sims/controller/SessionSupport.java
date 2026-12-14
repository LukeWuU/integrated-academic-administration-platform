package com.sims.controller;

import com.sims.model.AuthenticatedUser;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Base64;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;

/** Shared session and form security helpers. */
final class SessionSupport {
    static final String USER = "authenticatedUser";
    private static final String TOKEN = "csrfToken";
    private static final SecureRandom RANDOM = new SecureRandom();

    private SessionSupport() { }

    static void noStore(HttpServletResponse response) {
        response.setHeader("Cache-Control", "no-store");
        response.setHeader("X-Content-Type-Options", "nosniff");
        response.setHeader("X-Frame-Options", "DENY");
        response.setHeader("Referrer-Policy", "no-referrer");
    }

    static AuthenticatedUser user(HttpServletRequest request) {
        HttpSession session = request.getSession(false);
        return session == null ? null : (AuthenticatedUser) session.getAttribute(USER);
    }

    static String token(HttpSession session) {
        String token = (String) session.getAttribute(TOKEN);
        if (token == null) token = renewToken(session);
        return token;
    }

    static String renewToken(HttpSession session) {
        byte[] bytes = new byte[32];
        RANDOM.nextBytes(bytes);
        String token = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
        session.setAttribute(TOKEN, token);
        return token;
    }

    static boolean validToken(HttpServletRequest request) {
        HttpSession session = request.getSession(false);
        String supplied = request.getParameter(TOKEN);
        if (session == null || supplied == null || supplied.length() != 43) return false;
        String expected = (String) session.getAttribute(TOKEN);
        return expected != null && MessageDigest.isEqual(
                expected.getBytes(StandardCharsets.US_ASCII),
                supplied.getBytes(StandardCharsets.UTF_8));
    }

    static void redirect(HttpServletRequest request, HttpServletResponse response,
            String path) throws java.io.IOException {
        response.sendRedirect(request.getContextPath() + path);
    }
}
