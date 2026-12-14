package com.sims.controller;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import javax.imageio.ImageIO;

/** Deterministic checks for challenge and request limit behavior. */
public final class LoginSecurityCheck {
    private static int total;
    private static int passed;

    private static void check(String name, boolean success) {
        total++;
        if (success) passed++;
        System.out.println((success ? "[PASS] " : "[FAIL] ") + name);
    }

    public static void main(String[] args) throws Exception {
        long now = 100_000L;
        CaptchaChallenge valid = new CaptchaChallenge("AB23", now);
        check("Correct code", valid.consume("AB23", now));
        check("Single-use code", !valid.consume("AB23", now));
        check("Case-insensitive code", new CaptchaChallenge("AB23", now).consume("ab23", now));
        CaptchaChallenge wrong = new CaptchaChallenge("AB23", now);
        check("Incorrect code", !wrong.consume("CD45", now));
        check("Failed attempt consumes code", !wrong.consume("AB23", now));
        check("Missing code", !new CaptchaChallenge("AB23", now).consume(null, now));
        check("Last valid millisecond", new CaptchaChallenge("AB23", now).consume("AB23", now + 119_999));
        check("Expired code", !new CaptchaChallenge("AB23", now).consume("AB23", now + 120_000));
        check("Independent challenge state", new CaptchaChallenge("CD45", now).consume("CD45", now));
        ByteArrayOutputStream bytes = new ByteArrayOutputStream();
        boolean written = ImageIO.write(CaptchaChallenge.create(now).image(), "png", bytes);
        var image = ImageIO.read(new ByteArrayInputStream(bytes.toByteArray()));
        check("PNG image generation", written && image != null && image.getWidth() == 156 && image.getHeight() == 52);
        LoginRateLimiter limit = new LoginRateLimiter(5, 60_000, 2);
        boolean allowed = true;
        for (int i = 0; i < 5; i++) allowed &= limit.allow("first", now);
        check("Five requests allowed", allowed);
        check("Sixth request rejected", !limit.allow("first", now));
        check("Independent request key", limit.allow("second", now));
        check("Bounded key storage", !limit.allow("third", now));
        check("Window expiration", limit.allow("first", now + 60_000));
        check("Expired key cleanup", limit.allow("third", now + 60_000));
        System.out.println("Total Tests: " + total);
        System.out.println("Passed: " + passed);
        System.out.println("Failed: " + (total - passed));
        boolean success = total == 16 && passed == total;
        System.out.println("OVERALL RESULT: " + (success ? "PASS" : "FAIL"));
        if (!success) System.exit(1);
    }
}
