package com.sims.controller;

import com.sims.dao.UserAccountDao;
import com.sims.model.AuthenticatedUser;
import com.sims.util.DatabaseConnection;
import com.sims.util.CredentialStamp;
import java.io.IOException;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.Optional;
import javax.servlet.Filter;
import javax.servlet.FilterChain;
import javax.servlet.ServletException;
import javax.servlet.ServletRequest;
import javax.servlet.ServletResponse;
import javax.servlet.annotation.WebFilter;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;

/** Enforces session freshness and administrator access before protected requests. */
@WebFilter(filterName = "SessionGuardFilter", urlPatterns = {"/login", "/dashboard", "/system/*", "/account/password", "/students", "/grades", "/courses", "/classes", "/dormitories", "/status", "/moral"})
public final class SessionGuardFilter implements Filter {
    private final UserAccountDao accountDao = new UserAccountDao();

    @Override
    public void doFilter(ServletRequest request, ServletResponse response, FilterChain chain)
            throws IOException, ServletException {
        HttpServletRequest req = (HttpServletRequest) request;
        HttpServletResponse res = (HttpServletResponse) response;
        SessionSupport.noStore(res);
        String path = req.getServletPath();
        boolean login = "/login".equals(path);
        HttpSession session = req.getSession(false);
        AuthenticatedUser user = SessionSupport.user(req);

        if (user != null) {
            Object started = session.getAttribute(SessionPolicy.SIGNED_IN_AT);
            if (!(started instanceof Long) || !SessionPolicy.active((Long) started, System.nanoTime())) {
                session.invalidate();
                user = null;
            } else {
                try (Connection connection = DatabaseConnection.getConnection()) {
                    Optional<UserAccountDao.Account> result = accountDao.findByUsername(connection, user.username());
                    if (result.isEmpty() || !SessionPolicy.unchanged(user, result.get().user(), result.get().enabled())
                            || !CredentialStamp.of(result.get().passwordHash()).equals(session.getAttribute(CredentialStamp.SESSION_ATTRIBUTE))) {
                        session.invalidate();
                        user = null;
                    }
                } catch (SQLException | IllegalStateException exception) {
                    req.getServletContext().log("Session validation service unavailable.");
                    res.sendError(HttpServletResponse.SC_SERVICE_UNAVAILABLE);
                    return;
                }
            }
        }
        if (user == null && !login) {
            SessionSupport.redirect(req, res, "/login");
            return;
        }
        if (path.equals("/system") || path.startsWith("/system/")) {
            if (!SessionPolicy.canManage(user)) {
                res.sendError(HttpServletResponse.SC_FORBIDDEN);
                return;
            }
        }
        chain.doFilter(request, response);
    }
}
