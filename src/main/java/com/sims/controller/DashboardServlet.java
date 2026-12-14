package com.sims.controller;

import com.sims.model.AuthenticatedUser;
import java.io.IOException;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

/** Displays the signed-in user's home page. */
@WebServlet(name = "DashboardServlet", urlPatterns = "/dashboard")
public final class DashboardServlet extends HttpServlet {
    private static final long serialVersionUID = 1L;

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        SessionSupport.noStore(response);
        AuthenticatedUser user = SessionSupport.user(request);
        if (user == null) {
            SessionSupport.redirect(request, response, "/login");
            return;
        }
        request.setAttribute("currentUser", user);
        request.setAttribute("csrfToken", SessionSupport.token(request.getSession(false)));
        request.getRequestDispatcher("/WEB-INF/views/dashboard.jsp").forward(request, response);
    }
}
