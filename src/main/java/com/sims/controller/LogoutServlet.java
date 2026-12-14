package com.sims.controller;

import java.io.IOException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

/** Ends an authenticated session through a protected POST request. */
@WebServlet(name = "LogoutServlet", urlPatterns = "/logout")
public final class LogoutServlet extends HttpServlet {
    private static final long serialVersionUID = 1L;

    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws IOException {
        request.setCharacterEncoding("UTF-8");
        SessionSupport.noStore(response);
        if (SessionSupport.user(request) == null || !SessionSupport.validToken(request)) {
            response.sendError(HttpServletResponse.SC_FORBIDDEN);
            return;
        }
        request.getSession(false).invalidate();
        SessionSupport.redirect(request, response, "/login");
    }
}
