package com.sims.controller;
import com.sims.model.AuthenticatedUser;
import com.sims.service.DormitoryService;
import java.io.IOException;
import java.sql.SQLException;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.*;

/** Dormitory management requests and protected page rendering. */
@WebServlet(name="DormitoryServlet",urlPatterns="/dormitories")
public final class DormitoryServlet extends HttpServlet {
    private final DormitoryService service=new DormitoryService();
    @Override protected void doGet(HttpServletRequest req,HttpServletResponse res)throws IOException,ServletException {
        SessionSupport.noStore(res);AuthenticatedUser u=SessionSupport.user(req);
        try {service.view(u,req.getParameterMap()).forEach(req::setAttribute);req.setAttribute("currentUser",u);req.setAttribute("csrfToken",SessionSupport.token(req.getSession(false)));req.setAttribute("dormitoryNotice",req.getSession(false).getAttribute("dormitoryNotice"));req.getSession(false).removeAttribute("dormitoryNotice");req.getRequestDispatcher("/WEB-INF/views/dormitories.jsp").forward(req,res);}
        catch(DormitoryService.Rejected e){res.sendError(e.status,e.getMessage());}
        catch(SQLException e){getServletContext().log("Dormitory page SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}
    }
    @Override protected void doPost(HttpServletRequest req,HttpServletResponse res)throws IOException {
        req.setCharacterEncoding("UTF-8");SessionSupport.noStore(res);
        if(!SessionSupport.validToken(req)){res.sendError(403);return;}
        try {service.mutate(SessionSupport.user(req),req.getParameterMap());req.getSession(false).setAttribute("dormitoryNotice","Dormitory operation completed successfully.");SessionSupport.redirect(req,res,"/dormitories");}
        catch(DormitoryService.Rejected e){res.sendError(e.status,e.getMessage());}
        catch(SQLException e){if("23000".equals(e.getSQLState()))res.sendError(409,"Operation conflicts with existing records or identifiers.");else{getServletContext().log("Dormitory SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}}
    }
}
