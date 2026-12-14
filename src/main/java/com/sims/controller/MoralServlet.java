package com.sims.controller;
import com.sims.model.AuthenticatedUser;
import com.sims.service.MoralService;
import java.io.IOException;
import java.sql.SQLException;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.*;

/** Moral assessment requests and protected page rendering. */
@WebServlet(name="MoralServlet",urlPatterns="/moral")
public final class MoralServlet extends HttpServlet {
    private final MoralService service=new MoralService();
    @Override protected void doGet(HttpServletRequest req,HttpServletResponse res)throws IOException,ServletException {
        SessionSupport.noStore(res);AuthenticatedUser u=SessionSupport.user(req);
        try {service.view(u,req.getParameterMap()).forEach(req::setAttribute);req.setAttribute("currentUser",u);req.setAttribute("csrfToken",SessionSupport.token(req.getSession(false)));req.setAttribute("moralNotice",req.getSession(false).getAttribute("moralNotice"));req.getSession(false).removeAttribute("moralNotice");req.getRequestDispatcher("/WEB-INF/views/moral.jsp").forward(req,res);}
        catch(MoralService.Rejected e){res.sendError(e.status,e.getMessage());}
        catch(SQLException e){getServletContext().log("Moral page SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}
    }
    @Override protected void doPost(HttpServletRequest req,HttpServletResponse res)throws IOException {
        req.setCharacterEncoding("UTF-8");SessionSupport.noStore(res);
        if(!SessionSupport.validToken(req)){res.sendError(403);return;}
        try {service.mutate(SessionSupport.user(req),req.getParameterMap());req.getSession(false).setAttribute("moralNotice","Moral assessment operation completed successfully.");String category=req.getParameter("category"); String action=req.getParameter("action"); SessionSupport.redirect(req,res,"/moral"+("deleteCategory".equals(action)?"":"?category="+java.net.URLEncoder.encode(category,java.nio.charset.StandardCharsets.UTF_8)));}
        catch(MoralService.Rejected e){res.sendError(e.status,e.getMessage());}
        catch(SQLException e){if("23000".equals(e.getSQLState()))res.sendError(409,"Operation conflicts with existing records or identifiers.");else{getServletContext().log("Moral SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}}
    }
}
