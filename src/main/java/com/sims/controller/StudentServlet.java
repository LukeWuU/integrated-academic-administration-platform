package com.sims.controller;

import com.sims.model.AuthenticatedUser;
import com.sims.service.StudentService;
import java.io.IOException;
import java.sql.SQLException;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.*;

/** Handles student profile pages and protected mutations. */
@WebServlet(name="StudentServlet",urlPatterns="/students")
public final class StudentServlet extends HttpServlet {
    private final StudentService service=new StudentService();
    @Override protected void doGet(HttpServletRequest req,HttpServletResponse res) throws ServletException,IOException { render(req,res,null); }
    @Override protected void doPost(HttpServletRequest req,HttpServletResponse res) throws ServletException,IOException {
        req.setCharacterEncoding("UTF-8"); SessionSupport.noStore(res);
        AuthenticatedUser user=SessionSupport.user(req);
        if(!StudentService.canManage(user)||!SessionSupport.validToken(req)) { res.sendError(403);return; }
        try {
            service.write(user,req.getParameter("action"),req.getParameterMap());
            req.getSession(false).setAttribute("studentNotice","Student operation completed successfully.");
            SessionSupport.redirect(req,res,"/students");
        } catch(StudentService.Rejected e) { res.setStatus(e.status());render(req,res,e.getMessage()); }
        catch(SQLException e) {
            if("23000".equals(e.getSQLState())||e.getErrorCode()==3819) { res.setStatus(409);render(req,res,"The operation conflicts with a database constraint."); }
            else if(e.getSQLState()!=null && e.getSQLState().startsWith("22")) { res.setStatus(400);render(req,res,"One or more field values are outside the permitted range."); }
            else { getServletContext().log("Student operation unavailable.");res.sendError(503); }
        } catch(IllegalStateException e) {res.sendError(503);}
    }
    private void render(HttpServletRequest req,HttpServletResponse res,String error) throws ServletException,IOException {
        SessionSupport.noStore(res);
        AuthenticatedUser user=SessionSupport.user(req);
        if(user==null) {SessionSupport.redirect(req,res,"/login");return;}
        if(!StudentService.canRead(user)) {res.sendError(403);return;}
        try {
            service.page(user,req.getParameterMap()).forEach(req::setAttribute);
            req.setAttribute("currentUser",user); req.setAttribute("csrfToken",SessionSupport.token(req.getSession(false)));
            req.setAttribute("studentError",error); req.setAttribute("studentNotice",req.getSession(false).getAttribute("studentNotice"));req.getSession(false).removeAttribute("studentNotice");
            req.getRequestDispatcher("/WEB-INF/views/students.jsp").forward(req,res);
        } catch(StudentService.Rejected e) {res.sendError(e.status());}
        catch(SQLException e) {
            getServletContext().log("Student page SQL failure: SQLState="+e.getSQLState()+", vendorCode="+e.getErrorCode());
            res.sendError(503);
        } catch(IllegalStateException e) {
            getServletContext().log("Student page state failure: "+e.getClass().getName());
            res.sendError(503);
        }
    }
}
