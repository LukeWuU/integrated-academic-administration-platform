package com.sims.service;

import com.sims.model.AuthenticatedUser;
import com.sims.util.DatabaseConnection;
import java.sql.*;
import java.util.*;

/** Maintains the academic organization and exposes role-scoped class records. */
public final class ClassService {
    public static final int PAGE_SIZE = 6;
    public static final class Rejected extends Exception {
        public final int status;
        public Rejected(int status, String message) { super(message); this.status = status; }
    }
    private static void require(boolean ok, int status, String message) throws Rejected {
        if (!ok) throw new Rejected(status, message);
    }
    private static boolean has(AuthenticatedUser u, String type, String permission) {
        return u != null && type.equals(u.accountType()) && u.hasPermission(permission);
    }
    public static boolean admin(AuthenticatedUser u) { return has(u,"ADMINISTRATOR","organization.manage"); }
    public static boolean teacher(AuthenticatedUser u) { return has(u,"TEACHER","student.read.assigned"); }
    public static boolean student(AuthenticatedUser u) { return has(u,"STUDENT","student.read.self"); }
    public static boolean read(AuthenticatedUser u) { return admin(u) || teacher(u) || student(u); }
    public static boolean validId(String value, int max) { return value != null && !value.isEmpty() && value.length() <= max && value.matches("[A-Za-z0-9_-]+"); }
    public static String text(String value, int max, boolean mandatory) throws Rejected {
        String s=value==null?"":value.strip();
        require(s.length()<=max && (!mandatory || !s.isEmpty()),400,"Invalid or missing text field.");
        return s;
    }
    public static int page(String s) { try {return Math.max(1,Math.min(100000,Integer.parseInt(s)));} catch(NumberFormatException e){return 1;} }
    private static String param(Map<String,String[]> p,String k) { String[] v=p.get(k); return v==null || v.length==0 || v[0]==null?"":v[0].strip(); }
    private static String id(Map<String,String[]> p,String k,int max) throws Rejected {
        String s=param(p,k);require(validId(s,max),400,"Invalid record identifier.");return s;
    }
    private static String optionalId(Map<String,String[]> p,String k,int max) throws Rejected {
        String s=param(p,k);return s.isEmpty()?s:id(p,k,max);
    }
    private static void bind(PreparedStatement p,Object... args)throws SQLException {for(int i=0;i<args.length;i++)p.setObject(i+1,args[i]);}
    private static List<Map<String,Object>> rows(Connection c,String sql,Object... args)throws SQLException {
        try(PreparedStatement p=c.prepareStatement(sql)){bind(p,args);try(ResultSet r=p.executeQuery()){
            List<Map<String,Object>> out=new ArrayList<>();
            while(r.next()){Map<String,Object> row=new LinkedHashMap<>();for(int i=1;i<=r.getMetaData().getColumnCount();i++)row.put(r.getMetaData().getColumnLabel(i),r.getObject(i));out.add(row);}return out;
        }}
    }
    private static long count(Connection c,String sql,Object... args)throws SQLException {
        try(PreparedStatement p=c.prepareStatement(sql)){bind(p,args);try(ResultSet r=p.executeQuery()){r.next();return r.getLong(1);}}
    }
    private static void exec(Connection c,String sql,Object... args)throws SQLException {try(PreparedStatement p=c.prepareStatement(sql)){bind(p,args);p.executeUpdate();}}
    private static Map<String,Object> one(Connection c,String sql,int missing,Object... args)throws SQLException,Rejected {
        List<Map<String,Object>> result=rows(c,sql,args);require(result.size()==1,missing,"Record not available.");return result.get(0);
    }
    private static final String FROM=" FROM class_info cl JOIN major_info m ON m.major_id=cl.major_id AND m.college_id=cl.college_id JOIN college_info co ON co.college_id=cl.college_id";
    private static final String COLUMNS="SELECT cl.*,m.major_name,co.college_name";
    private static String scope(AuthenticatedUser u,List<Object> args) {
        if(teacher(u)){args.add(u.ownerId());return " AND EXISTS (SELECT 1 FROM lesson_info l WHERE l.class_id=cl.class_id AND l.teacher_id=?)";}
        if(student(u)){args.add(u.ownerId());return " AND EXISTS (SELECT 1 FROM student_info s WHERE s.class_id=cl.class_id AND s.student_id=?)";}
        return "";
    }
    public Map<String,Object> view(AuthenticatedUser u,Map<String,String[]> p)throws SQLException,Rejected {
        require(read(u),403,"Access denied.");
        String q=text(param(p,"q"),100,false), college=optionalId(p,"college_id",10), major=optionalId(p,"major_id",8), member=optionalId(p,"student_id",16), selected=optionalId(p,"id",6);
        List<Object> args=new ArrayList<>();String where=" WHERE 1=1"+scope(u,args);
        if(!q.isEmpty()){where+=" AND (LOCATE(?,cl.class_id)>0 OR LOCATE(?,cl.class_name)>0 OR LOCATE(?,m.major_name)>0)";args.add(q);args.add(q);args.add(q);}
        if(!college.isEmpty()){where+=" AND cl.college_id=?";args.add(college);}
        if(!major.isEmpty()){where+=" AND cl.major_id=?";args.add(major);}
        if(!member.isEmpty()){
            where+=" AND EXISTS(SELECT 1 FROM student_info s WHERE s.class_id=cl.class_id AND s.student_id=?";
            args.add(member);if(student(u)){where+=" AND s.student_id=?";args.add(u.ownerId());}where+=")";
        }
        Map<String,Object> out=new HashMap<>();out.put("canManageClasses",admin(u));out.put("q",q);out.put("collegeFilter",college);out.put("majorFilter",major);out.put("studentFilter",member);
        try(Connection c=DatabaseConnection.getConnection()){
            c.setReadOnly(true);c.setAutoCommit(false);
            try {
                long total=count(c,"SELECT COUNT(*)"+FROM+where,args.toArray());
                long pages=Math.max(1,(total+PAGE_SIZE-1)/PAGE_SIZE);int current=(int)Math.min(page(param(p,"page")),pages);
                out.put("total",total);out.put("pages",pages);out.put("pageNumber",current);
                args.add(PAGE_SIZE);args.add((current-1)*PAGE_SIZE);
                out.put("classes",rows(c,COLUMNS+FROM+where+" ORDER BY cl.class_id LIMIT ? OFFSET ?",args.toArray()));
                if(!selected.isEmpty()){
                    List<Object> a=new ArrayList<>();String sc=scope(u,a);a.add(selected);
                    Map<String,Object> detail=one(c,COLUMNS+FROM+" WHERE 1=1"+sc+" AND cl.class_id=?",404,a.toArray());out.put("selected",detail);
                    String classId=detail.get("class_id").toString();
                    String roster="SELECT student_id,student_name FROM student_info WHERE class_id=?";
                    out.put("members",student(u)?rows(c,roster+" AND student_id=? ORDER BY student_id",classId,u.ownerId()):rows(c,roster+" ORDER BY student_id",classId));
                    String lessons="SELECT l.teacher_id,t.teacher_name,l.course_id,co.course_name,DATE_FORMAT(l.class_time,'%Y-%m-%d %H:%i:%s') AS class_time FROM lesson_info l JOIN teacher_info t ON t.teacher_id=l.teacher_id JOIN course_info co ON co.course_id=l.course_id WHERE l.class_id=?";
                    out.put("lessons",teacher(u)?rows(c,lessons+" AND l.teacher_id=? ORDER BY l.class_time,l.course_id,l.teacher_id",classId,u.ownerId()):rows(c,lessons+" ORDER BY l.class_time,l.course_id,l.teacher_id",classId));
                }
                if(admin(u)){
                    out.put("colleges",rows(c,"SELECT * FROM college_info ORDER BY college_id"));
                    out.put("majors",rows(c,"SELECT m.*,c.college_name FROM major_info m JOIN college_info c ON c.college_id=m.college_id ORDER BY m.major_id"));
                    String ec=optionalId(p,"edit_college",10),em=optionalId(p,"edit_major",8);
                    if(!ec.isEmpty())out.put("editCollege",one(c,"SELECT * FROM college_info WHERE college_id=?",404,ec));
                    if(!em.isEmpty())out.put("editMajor",one(c,"SELECT * FROM major_info WHERE major_id=?",404,em));
                }
            } finally {c.rollback();}
        }
        return out;
    }
    private static String value(Map<String,String[]> p,String k,int max,boolean required)throws Rejected {String s=text(param(p,k),max,required);return s.isEmpty()?null:s;}
    private static void absent(Connection c,String sql,String id)throws SQLException,Rejected {require(count(c,sql,id)==0,409,"Remove dependent records before this operation.");}
    public void mutate(AuthenticatedUser u,Map<String,String[]> p)throws SQLException,Rejected {
        require(admin(u),403,"Access denied.");String action=param(p,"action");
        try(Connection c=DatabaseConnection.getConnection()){
            c.setAutoCommit(false);
            try {
                // Use the same organization lock order as student and course maintenance.
                rows(c,"SELECT college_id FROM college_info ORDER BY college_id FOR UPDATE");
                switch(action){
                    case "collegeCreate","collegeUpdate","collegeDelete" -> {
                        String k=id(p,"college_id",10);
                        if(action.equals("collegeDelete")){
                            one(c,"SELECT college_id FROM college_info WHERE college_id=? FOR UPDATE",404,k);
                            absent(c,"SELECT COUNT(*) FROM major_info WHERE college_id=?",k);
                            absent(c,"SELECT COUNT(*) FROM class_info WHERE college_id=?",k);
                            absent(c,"SELECT COUNT(*) FROM student_info WHERE college_id=?",k);
                            absent(c,"SELECT COUNT(*) FROM teacher_info WHERE college_id=?",k);
                            exec(c,"DELETE FROM college_info WHERE college_id=?",k);
                        } else {
                            String name=value(p,"college_name",100,true),type=value(p,"college_type",50,false),university=value(p,"university_name",100,false),address=value(p,"college_address",200,false),remark=value(p,"remark",200,false);
                            if(action.equals("collegeCreate"))exec(c,"INSERT INTO college_info(college_id,college_name,college_type,university_name,college_address,remark) VALUES(?,?,?,?,?,?)",k,name,type,university,address,remark);
                            else {one(c,"SELECT college_id FROM college_info WHERE college_id=? FOR UPDATE",404,k);exec(c,"UPDATE college_info SET college_name=?,college_type=?,university_name=?,college_address=?,remark=? WHERE college_id=?",name,type,university,address,remark,k);}
                        }
                    }
                    case "majorCreate","majorUpdate","majorDelete" -> {
                        String k=id(p,"major_id",8);
                        if(action.equals("majorDelete")){
                            one(c,"SELECT major_id FROM major_info WHERE major_id=? FOR UPDATE",404,k);
                            absent(c,"SELECT COUNT(*) FROM class_info WHERE major_id=?",k);absent(c,"SELECT COUNT(*) FROM student_info WHERE major_id=?",k);
                            exec(c,"DELETE FROM major_info WHERE major_id=?",k);
                        }else{
                            String co=id(p,"college_id",10),name=value(p,"major_name",100,true),type=value(p,"major_type",50,false),remark=value(p,"remark",200,false);
                            co=one(c,"SELECT college_id FROM college_info WHERE college_id=? FOR UPDATE",400,co).get("college_id").toString();
                            if(action.equals("majorCreate"))exec(c,"INSERT INTO major_info(major_id,major_name,major_type,college_id,remark) VALUES(?,?,?,?,?)",k,name,type,co,remark);
                            else{
                                Map<String,Object> old=one(c,"SELECT college_id FROM major_info WHERE major_id=? FOR UPDATE",404,k);
                                if(!co.equals(old.get("college_id"))){absent(c,"SELECT COUNT(*) FROM class_info WHERE major_id=?",k);absent(c,"SELECT COUNT(*) FROM student_info WHERE major_id=?",k);}
                                exec(c,"UPDATE major_info SET major_name=?,major_type=?,college_id=?,remark=? WHERE major_id=?",name,type,co,remark,k);
                            }
                        }
                    }
                    case "classCreate","classUpdate","classDelete" -> {
                        String k=id(p,"class_id",6);
                        if(action.equals("classDelete")){
                            one(c,"SELECT class_id FROM class_info WHERE class_id=? FOR UPDATE",404,k);
                            absent(c,"SELECT COUNT(*) FROM student_info WHERE class_id=?",k);absent(c,"SELECT COUNT(*) FROM lesson_info WHERE class_id=?",k);
                            exec(c,"DELETE FROM class_info WHERE class_id=?",k);
                        }else{
                            String m=id(p,"major_id",8),name=value(p,"class_name",100,true),remark=value(p,"remark",200,false);
                            Map<String,Object> parent=one(c,"SELECT major_id,college_id FROM major_info WHERE major_id=? FOR UPDATE",400,m);
                            m=parent.get("major_id").toString();String co=parent.get("college_id").toString();
                            if(action.equals("classCreate"))exec(c,"INSERT INTO class_info(class_id,major_id,class_name,college_id,remark) VALUES(?,?,?,?,?)",k,m,name,co,remark);
                            else {
                                Map<String,Object> old=one(c,"SELECT major_id,college_id FROM class_info WHERE class_id=? FOR UPDATE",404,k);
                                if(!m.equals(old.get("major_id")) || !co.equals(old.get("college_id"))){absent(c,"SELECT COUNT(*) FROM student_info WHERE class_id=?",k);absent(c,"SELECT COUNT(*) FROM lesson_info WHERE class_id=?",k);}
                                exec(c,"UPDATE class_info SET major_id=?,class_name=?,college_id=?,remark=? WHERE class_id=?",m,name,co,remark,k);
                            }
                        }
                    }
                    default -> throw new Rejected(400,"Invalid operation.");
                }
                c.commit();
            }catch(SQLException|Rejected|RuntimeException e){c.rollback();throw e;}
        }
    }
}
