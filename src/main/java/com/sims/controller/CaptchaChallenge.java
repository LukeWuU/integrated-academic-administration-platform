package com.sims.controller;

import java.awt.Color;
import java.awt.Font;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.security.SecureRandom;
import java.util.Locale;
import java.util.Objects;

/** A short-lived, single-use login challenge. */
final class CaptchaChallenge {
    static final long TTL_MILLIS = 120_000L;
    private static final String ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
    private static final SecureRandom RANDOM = new SecureRandom();
    private final String answer;
    private final long issuedAt;
    private boolean used;

    CaptchaChallenge(String answer, long issuedAt) {
        this.answer = Objects.requireNonNull(answer);
        this.issuedAt = issuedAt;
    }

    static CaptchaChallenge create(long now) {
        StringBuilder code = new StringBuilder(4);
        for (int i = 0; i < 4; i++) {
            code.append(ALPHABET.charAt(RANDOM.nextInt(ALPHABET.length())));
        }
        return new CaptchaChallenge(code.toString(), now);
    }

    synchronized boolean active(long now) {
        return !used && now >= issuedAt && now - issuedAt < TTL_MILLIS;
    }

    synchronized boolean consume(String supplied, long now) {
        boolean valid = active(now);
        used = true;
        return valid && supplied != null && supplied.length() == 4
                && answer.equals(supplied.toUpperCase(Locale.ROOT));
    }

    BufferedImage image() {
        BufferedImage image = new BufferedImage(156, 52, BufferedImage.TYPE_INT_RGB);
        Graphics2D graphics = image.createGraphics();
        try {
            graphics.setRenderingHint(RenderingHints.KEY_ANTIALIASING,
                    RenderingHints.VALUE_ANTIALIAS_ON);
            graphics.setColor(new Color(242, 246, 250));
            graphics.fillRect(0, 0, 156, 52);
            graphics.setColor(new Color(164, 184, 201));
            for (int i = 0; i < 7; i++) {
                graphics.drawLine(RANDOM.nextInt(156), RANDOM.nextInt(52),
                        RANDOM.nextInt(156), RANDOM.nextInt(52));
            }
            graphics.setFont(new Font(Font.MONOSPACED, Font.BOLD, 30));
            graphics.setColor(new Color(26, 54, 83));
            for (int i = 0; i < answer.length(); i++) {
                graphics.drawString(answer.substring(i, i + 1),
                        15 + 34 * i, 35 + RANDOM.nextInt(7));
            }
        } finally {
            graphics.dispose();
        }
        return image;
    }
}
