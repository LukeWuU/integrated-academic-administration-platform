package com.sims.controller;

import com.sims.model.AuthenticatedUser;
import com.sims.service.ManagementService;
import com.sims.util.CredentialStamp;
import java.io.IOException;
import java.sql.SQLException;
import java.util.Set;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.*;

/** Serves administrative account and role pages and personal password changes. */
@WebServlet(name="ManagementServlet", urlPatterns={"/system/accounts","/system/roles","/account/password"})
public final class ManagementServlet extends HttpServlet {
    private static final long serialVersionUID = 1L;
    private final ManagementService service = new ManagementService();
    private final LoginRateLimiter passwordAttempts = new LoginRateLimiter(8,60_000L,4096);

    private static String page(HttpServletRequest req) {
        return switch (req.getServletPath()) {
            case "/system/accounts" -> "accounts";
            case "/system/roles" -> "roles";
            default -> "password";
        };
    }
    private static boolean allowed(AuthenticatedUser user, String page) {
        return user != null && ("password".equals(page) ? user.hasPermission("password.change.self") : ManagementService.canManage(user));
    }
    private static boolean validAction(String page, String action) {
        return action != null && switch (page) {
            case "accounts" -> Set.of("createAccount","updateAccount","deleteAccount","resetPassword").contains(action);
            case "roles" -> Set.of("createRole","updateRole","deleteRole").contains(action);
            default -> "changePassword".equals(action);
        };
    }
    @Override protected void doGet(HttpServletRequest req, HttpServletResponse res) throws IOException, ServletException {
        render(req,res,null);
    }
    @Override protected void doPost(HttpServletRequest req, HttpServletResponse res) throws IOException, ServletException {
        req.setCharacterEncoding("UTF-8");
        SessionSupport.noStore(res);
        AuthenticatedUser user = SessionSupport.user(req);
        String page = page(req), action = req.getParameter("action");
        if (!allowed(user,page) || !SessionSupport.validToken(req)) { res.sendError(403); return; }
        if (!validAction(page,action)) { res.sendError(400); return; }
        if (Set.of("resetPassword","changePassword").contains(action) &&
                !passwordAttempts.allow(Long.toString(user.accountId()),System.nanoTime()/1_000_000L)) {
            res.setHeader("Retry-After","60"); res.sendError(429); return;
        }
        try {
            service.write(user,(String)req.getSession(false).getAttribute(CredentialStamp.SESSION_ATTRIBUTE),action,req.getParameterMap());
            if ("changePassword".equals(action)) {
                req.getSession(false).invalidate();
                SessionSupport.redirect(req,res,"/login");
            } else {
                req.getSession(false).setAttribute("managementNotice","Operation completed successfully.");
                SessionSupport.redirect(req,res,req.getServletPath());
            }
        } catch (ManagementService.Rejected ex) {
            if (ex.status()==403) { res.sendError(403); return; }
            res.setStatus(ex.status()); render(req,res,ex.getMessage());
        } catch (SQLException ex) {
            if ("23000".equals(ex.getSQLState()) || ex.getErrorCode()==3819) {
                res.setStatus(409); render(req,res,"The operation conflicts with an existing record or database constraint.");
            } else { getServletContext().log("Management transaction unavailable."); res.sendError(503); }
        } catch (IllegalStateException ex) { res.sendError(503); }
    }
    private void render(HttpServletRequest req,HttpServletResponse res,String error) throws IOException,ServletException {
        SessionSupport.noStore(res);
        AuthenticatedUser user=SessionSupport.user(req); String page=page(req);
        if (user==null) { SessionSupport.redirect(req,res,"/login"); return; }
        if (!allowed(user,page)) { res.sendError(403); return; }
        HttpSession session=req.getSession(false);
        req.setAttribute("currentUser",user); req.setAttribute("csrfToken",SessionSupport.token(session));
        req.setAttribute("managementPage",page); req.setAttribute("managementError",error);
        req.setAttribute("managementNotice",session.getAttribute("managementNotice")); session.removeAttribute("managementNotice");
        try {
            if (!"password".equals(page)) service.page(user,page,error==null?req.getParameter("role"):null).forEach(req::setAttribute);
            req.getRequestDispatcher("/WEB-INF/views/management.jsp").forward(req,res);
        } catch (ManagementService.Rejected ex) { res.sendError(ex.status()); }
        catch (SQLException | IllegalStateException ex) { getServletContext().log("Management page unavailable."); res.sendError(503); }
    }
}
