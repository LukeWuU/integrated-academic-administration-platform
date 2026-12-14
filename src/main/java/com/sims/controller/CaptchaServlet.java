package com.sims.controller;

import java.io.IOException;
import javax.imageio.ImageIO;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;

/** Serves the current session challenge as a non-cacheable PNG image. */
@WebServlet(name = "CaptchaServlet", urlPatterns = "/captcha")
public final class CaptchaServlet extends HttpServlet {
    private static final long serialVersionUID = 1L;
    static final String CHALLENGE = "loginCaptcha";

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws IOException {
        SessionSupport.noStore(response);
        HttpSession session = request.getSession(false);
        CaptchaChallenge challenge = session == null ? null
                : (CaptchaChallenge) session.getAttribute(CHALLENGE);
        if (challenge == null || !challenge.active(System.currentTimeMillis())
                || SessionSupport.user(request) != null) {
            response.sendError(HttpServletResponse.SC_NOT_FOUND);
            return;
        }
        response.setContentType("image/png");
        ImageIO.write(challenge.image(), "png", response.getOutputStream());
    }
}
