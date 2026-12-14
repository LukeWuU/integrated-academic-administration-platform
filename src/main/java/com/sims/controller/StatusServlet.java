package com.sims.controller;
import com.sims.model.AuthenticatedUser;
import com.sims.service.StatusService;
import java.io.IOException;
import java.sql.SQLException;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.*;

/** Status management requests and protected page rendering. */
@WebServlet(name="StatusServlet",urlPatterns="/status")
public final class StatusServlet extends HttpServlet {
    private final StatusService service=new StatusService();
    @Override protected void doGet(HttpServletRequest req,HttpServletResponse res)throws IOException,ServletException {
        SessionSupport.noStore(res);AuthenticatedUser u=SessionSupport.user(req);
        try {service.view(u,req.getParameterMap()).forEach(req::setAttribute);req.setAttribute("currentUser",u);req.setAttribute("csrfToken",SessionSupport.token(req.getSession(false)));req.setAttribute("statusNotice",req.getSession(false).getAttribute("statusNotice"));req.getSession(false).removeAttribute("statusNotice");req.getRequestDispatcher("/WEB-INF/views/status.jsp").forward(req,res);}
        catch(StatusService.Rejected e){res.sendError(e.status,e.getMessage());}
        catch(SQLException e){getServletContext().log("Status page SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}
    }
    @Override protected void doPost(HttpServletRequest req,HttpServletResponse res)throws IOException {
        req.setCharacterEncoding("UTF-8");SessionSupport.noStore(res);
        if(!SessionSupport.validToken(req)){res.sendError(403);return;}
        try {service.mutate(SessionSupport.user(req),req.getParameterMap());req.getSession(false).setAttribute("statusNotice","Status operation completed successfully.");SessionSupport.redirect(req,res,"/status");}
        catch(StatusService.Rejected e){res.sendError(e.status,e.getMessage());}
        catch(SQLException e){if("23000".equals(e.getSQLState()))res.sendError(409,"Operation conflicts with existing records or identifiers.");else{getServletContext().log("Status SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}}
    }
}
