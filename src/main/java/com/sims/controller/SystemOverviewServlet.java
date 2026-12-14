package com.sims.controller;

import com.sims.model.AuthenticatedUser;
import java.io.IOException;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

/** Displays the administrator's system management entry page. */
@WebServlet(name = "SystemOverviewServlet", urlPatterns = "/system/overview")
public final class SystemOverviewServlet extends HttpServlet {
    private static final long serialVersionUID = 1L;

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws IOException, ServletException {
        SessionSupport.noStore(response);
        AuthenticatedUser user = SessionSupport.user(request);
        if (user == null) {
            SessionSupport.redirect(request, response, "/login");
            return;
        }
        if (!SessionPolicy.canManage(user)) {
            response.sendError(HttpServletResponse.SC_FORBIDDEN);
            return;
        }
        request.setAttribute("currentUser", user);
        request.setAttribute("csrfToken", SessionSupport.token(request.getSession(false)));
        request.setAttribute("systemOverview", true);
        request.getRequestDispatcher("/WEB-INF/views/dashboard.jsp").forward(request, response);
    }
}
