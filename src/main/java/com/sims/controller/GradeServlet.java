package com.sims.controller;

import com.sims.model.AuthenticatedUser;
import com.sims.service.GradeService;
import com.sims.service.GradeWorkbook;
import java.io.IOException;
import java.sql.SQLException;
import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.annotation.MultipartConfig;
import javax.servlet.http.*;

/** Handles grade management and review requests. */
@WebServlet(name="GradeServlet",urlPatterns="/grades")
@MultipartConfig(maxFileSize=1048576,maxRequestSize=1100000,fileSizeThreshold=0)
public final class GradeServlet extends HttpServlet {
    private final GradeService service=new GradeService();
    @Override protected void doGet(HttpServletRequest req,HttpServletResponse res)throws ServletException,IOException{render(req,res,null);}
    @Override protected void doPost(HttpServletRequest req,HttpServletResponse res)throws ServletException,IOException{
        req.setCharacterEncoding("UTF-8");SessionSupport.noStore(res);AuthenticatedUser u=SessionSupport.user(req);
        try{
            if(!GradeService.read(u)||!SessionSupport.validToken(req)){res.sendError(403);return;}
            if("import".equals(req.getParameter("action"))){if(!GradeService.admin(u)&&!GradeService.writer(u)){res.sendError(403);return;}Part part=req.getPart("workbook");if(part==null||part.getSize()==0||part.getSubmittedFileName()==null||!part.getSubmittedFileName().toLowerCase(java.util.Locale.ROOT).endsWith(".xlsx")){res.sendError(400);return;}try(var in=part.getInputStream()){service.insert(u,GradeWorkbook.read(in));}finally{part.delete();}}
            else service.mutate(u,req.getParameterMap());
            req.getSession(false).setAttribute("gradeNotice","Grade operation completed successfully.");SessionSupport.redirect(req,res,"/grades");
        }catch(GradeService.Rejected e){res.setStatus(e.status);render(req,res,e.getMessage());}
        catch(SQLException e){if("23000".equals(e.getSQLState())){res.setStatus(409);render(req,res,"Grade operation conflicts with existing data.");}else{getServletContext().log("Grade SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}}
        catch(IllegalStateException e){res.sendError(400);}
    }
    private void render(HttpServletRequest req,HttpServletResponse res,String error)throws ServletException,IOException{
        SessionSupport.noStore(res);AuthenticatedUser u=SessionSupport.user(req);if(!GradeService.read(u)){res.sendError(403);return;}
        try{service.view(u,req.getParameterMap()).forEach(req::setAttribute);req.setAttribute("currentUser",u);req.setAttribute("csrfToken",SessionSupport.token(req.getSession(false)));req.setAttribute("gradeError",error);req.setAttribute("gradeNotice",req.getSession(false).getAttribute("gradeNotice"));req.getSession(false).removeAttribute("gradeNotice");req.getRequestDispatcher("/WEB-INF/views/grades.jsp").forward(req,res);}
        catch(GradeService.Rejected e){res.sendError(e.status);}catch(SQLException e){getServletContext().log("Grade page SQL failure: "+e.getSQLState()+" / "+e.getErrorCode());res.sendError(503);}
    }
}
