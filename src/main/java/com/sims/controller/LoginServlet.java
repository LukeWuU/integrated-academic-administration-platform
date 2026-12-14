package com.sims.controller;

import com.sims.dao.UserAccountDao;
import com.sims.util.CredentialStamp;
import com.sims.service.AuthenticationService;
import java.io.IOException;
import java.sql.SQLException;
import java.util.Arrays;
import java.util.Optional;
import java.util.Locale;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;

/** Handles the login form and establishes authenticated sessions. */
@WebServlet(name = "LoginServlet", urlPatterns = "/login")
public final class LoginServlet extends HttpServlet {
    private static final long serialVersionUID = 1L;
    private final AuthenticationService authentication = new AuthenticationService();
    private final LoginRateLimiter addressLimit = new LoginRateLimiter(40, 60_000L, 4096);
    private final LoginRateLimiter accountLimit = new LoginRateLimiter(5, 60_000L, 4096);

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        SessionSupport.noStore(response);
        if (SessionSupport.user(request) != null) {
            SessionSupport.redirect(request, response, "/dashboard");
            return;
        }
        render(request, response);
    }

    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        request.setCharacterEncoding("UTF-8");
        SessionSupport.noStore(response);
        if (!SessionSupport.validToken(request)) {
            response.sendError(HttpServletResponse.SC_FORBIDDEN);
            return;
        }
        if (SessionSupport.user(request) != null) {
            SessionSupport.redirect(request, response, "/dashboard");
            return;
        }
        String username = request.getParameter("username");
        long now = System.currentTimeMillis();
        long limitTime = System.nanoTime() / 1_000_000L;
        HttpSession session = request.getSession(false);
        CaptchaChallenge challenge = (CaptchaChallenge) session.getAttribute(CaptchaServlet.CHALLENGE);
        boolean captchaValid = challenge != null && challenge.consume(request.getParameter("captcha"), now);
        if (!addressLimit.allow(request.getRemoteAddr(), limitTime)) {
            rejectLimited(request, response);
            return;
        }
        if (!captchaValid) {
            request.setAttribute("loginError", "Invalid or expired verification code.");
            render(request, response);
            return;
        }
        String accountKey = username == null || username.length() > 50
                ? "" : username.toLowerCase(Locale.ROOT);
        if (!accountLimit.allow(accountKey, limitTime)) {
            rejectLimited(request, response);
            return;
        }
        String supplied = request.getParameter("password");
        char[] password = supplied == null ? new char[0] : supplied.toCharArray();
        try {
            Optional<UserAccountDao.Account> result = authentication.authenticateAccount(username, password);
            if (result.isEmpty()) {
                request.setAttribute("loginError", "Invalid username or password.");
                render(request, response);
                return;
            }
            session.removeAttribute(CaptchaServlet.CHALLENGE);
            request.changeSessionId();
            session.setAttribute(SessionSupport.USER, result.get().user());
            session.setAttribute(CredentialStamp.SESSION_ATTRIBUTE, CredentialStamp.of(result.get().passwordHash()));
            session.setAttribute(SessionPolicy.SIGNED_IN_AT, System.nanoTime());
            session.setMaxInactiveInterval(SessionPolicy.IDLE_SECONDS);
            SessionSupport.renewToken(session);
            SessionSupport.redirect(request, response, "/dashboard");
        } catch (SQLException | IllegalStateException exception) {
            getServletContext().log("Authentication service unavailable.");
            response.setStatus(HttpServletResponse.SC_SERVICE_UNAVAILABLE);
            request.setAttribute("loginError", "Sign-in is temporarily unavailable.");
            render(request, response);
        } finally {
            Arrays.fill(password, '\0');
        }
    }

    private void rejectLimited(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        response.setStatus(429);
        response.setHeader("Retry-After", "60");
        request.setAttribute("loginError", "Too many login attempts. Try again later.");
        render(request, response);
    }

    private void render(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        HttpSession session = request.getSession(true);
        session.setAttribute(CaptchaServlet.CHALLENGE, CaptchaChallenge.create(System.currentTimeMillis()));
        request.setAttribute("csrfToken", SessionSupport.token(session));
        request.getRequestDispatcher("/WEB-INF/views/login.jsp").forward(request, response);
    }
}
