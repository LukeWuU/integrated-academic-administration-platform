package com.sims.controller;
import com.sims.model.AuthenticatedUser;
import com.sims.service.ClassService;
import java.io.IOException;
import java.sql.SQLException;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.*;

/** Class management requests and protected page rendering. */
@WebServlet(name="ClassServlet",urlPatterns="/classes")
public final class ClassServlet extends HttpServlet {
    private final ClassService service=new ClassService();
    @Override protected void doGet(HttpServletRequest req,HttpServletResponse res)throws IOException,ServletException {
        SessionSupport.noStore(res);AuthenticatedUser u=SessionSupport.user(req);
        try {service.view(u,req.getParameterMap()).forEach(req::setAttribute);req.setAttribute("currentUser",u);req.setAttribute("csrfToken",SessionSupport.token(req.getSession(false)));req.setAttribute("classNotice",req.getSession(false).getAttribute("classNotice"));req.getSession(false).removeAttribute("classNotice");req.getRequestDispatcher("/WEB-INF/views/classes.jsp").forward(req,res);}
        catch(ClassService.Rejected e){res.sendError(e.status,e.getMessage());}
        catch(SQLException e){getServletContext().log("Class page SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}
    }
    @Override protected void doPost(HttpServletRequest req,HttpServletResponse res)throws IOException {
        req.setCharacterEncoding("UTF-8");SessionSupport.noStore(res);
        if(!SessionSupport.validToken(req)){res.sendError(403);return;}
        try {service.mutate(SessionSupport.user(req),req.getParameterMap());req.getSession(false).setAttribute("classNotice","Class operation completed successfully.");SessionSupport.redirect(req,res,"/classes");}
        catch(ClassService.Rejected e){res.sendError(e.status,e.getMessage());}
        catch(SQLException e){if("23000".equals(e.getSQLState()))res.sendError(409,"Operation conflicts with existing records or identifiers.");else{getServletContext().log("Class SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}}
    }
}
