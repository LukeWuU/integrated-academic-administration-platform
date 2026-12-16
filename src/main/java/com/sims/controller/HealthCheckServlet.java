package com.sims.controller;

import java.io.IOException;
import java.time.Instant;

import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

/**
 * Provides application health information and verifies
 * the availability of the web application.
 */
@WebServlet(name = "HealthCheckServlet", urlPatterns = "/health")
public class HealthCheckServlet extends HttpServlet {

    private static final long serialVersionUID = 1L;

    @Override
    protected void doGet(
            HttpServletRequest request,
            HttpServletResponse response)
            throws ServletException, IOException {

        response.setCharacterEncoding("UTF-8");
        response.setContentType("text/html;charset=UTF-8");
        response.setHeader("Cache-Control", "no-store");

        request.setAttribute(
                "applicationName",
                "Integrated Academic Administration Platform");

        request.setAttribute("applicationVersion", "1.0.0-SNAPSHOT");
        request.setAttribute("applicationStatus", "OPERATIONAL");
        request.setAttribute("controllerStatus", "AVAILABLE");
        request.setAttribute("serverTime", Instant.now().toString());

        request.getRequestDispatcher("/WEB-INF/views/health.jsp")
                .forward(request, response);
    }
}
