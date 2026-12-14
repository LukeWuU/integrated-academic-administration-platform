package com.sims.controller;
import com.sims.model.AuthenticatedUser;
import com.sims.service.CourseService;
import java.io.IOException;
import java.sql.SQLException;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.*;

/** Course management requests and protected page rendering. */
@WebServlet(name="CourseServlet",urlPatterns="/courses")
public final class CourseServlet extends HttpServlet {
    private final CourseService service=new CourseService();
    @Override protected void doGet(HttpServletRequest req,HttpServletResponse res)throws IOException,ServletException {
        SessionSupport.noStore(res);AuthenticatedUser u=SessionSupport.user(req);
        try {service.view(u,req.getParameterMap()).forEach(req::setAttribute);req.setAttribute("currentUser",u);req.setAttribute("csrfToken",SessionSupport.token(req.getSession(false)));req.setAttribute("courseNotice",req.getSession(false).getAttribute("courseNotice"));req.getSession(false).removeAttribute("courseNotice");req.getRequestDispatcher("/WEB-INF/views/courses.jsp").forward(req,res);}
        catch(CourseService.Rejected e){res.sendError(e.status,e.getMessage());}
        catch(SQLException e){getServletContext().log("Course page SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}
    }
    @Override protected void doPost(HttpServletRequest req,HttpServletResponse res)throws IOException {
        req.setCharacterEncoding("UTF-8");SessionSupport.noStore(res);
        if(!SessionSupport.validToken(req)){res.sendError(403);return;}
        try {String id=service.mutate(SessionSupport.user(req),req.getParameterMap());req.getSession(false).setAttribute("courseNotice","Course operation completed successfully.");SessionSupport.redirect(req,res,"/courses"+(id==null?"":"?id="+id));}
        catch(CourseService.Rejected e){res.sendError(e.status,e.getMessage());}
        catch(SQLException e){if("23000".equals(e.getSQLState()))res.sendError(409,"Operation conflicts with existing records or identifiers.");else{getServletContext().log("Course SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}}
    }
}
