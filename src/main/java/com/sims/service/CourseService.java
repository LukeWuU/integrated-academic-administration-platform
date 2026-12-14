package com.sims.service;

import com.sims.model.AuthenticatedUser;
import com.sims.util.DatabaseConnection;
import java.math.BigDecimal;
import java.sql.*;
import java.time.*;
import java.time.format.DateTimeParseException;
import java.util.*;

/** Course catalog, teaching assignments, textbook and selection management. */
public final class CourseService {
    public static final int PAGE_SIZE = 6;
    public static final class Rejected extends Exception {
        public final int status;
        public Rejected(int status, String message) { super(message); this.status = status; }
    }
    private static void require(boolean condition, int status, String message) throws Rejected {
        if (!condition) throw new Rejected(status, message);
    }
    private static boolean has(AuthenticatedUser u, String type, String permission) {
        return u != null && type.equals(u.accountType()) && u.hasPermission(permission);
    }
    public static boolean admin(AuthenticatedUser u) { return has(u,"ADMINISTRATOR","course.manage"); }
    public static boolean teacher(AuthenticatedUser u) { return has(u,"TEACHER","course.read.assigned"); }
    public static boolean student(AuthenticatedUser u) { return has(u,"STUDENT","course.read.self"); }
    public static boolean read(AuthenticatedUser u) { return admin(u) || teacher(u) || student(u); }
    public static boolean validId(String v,int max) { return v != null && v.length() <= max && v.matches("[A-Za-z0-9_-]+"); }
    public static String text(String v,int max,boolean required) throws Rejected {
        String s=v==null?"":v.strip(); require(s.length()<=max && (!required || !s.isEmpty()),400,"Invalid or missing text field."); return s;
    }
    public static long number(String v,long minimum,long maximum) throws Rejected {
        require(v!=null && v.matches("[0-9]{1,10}"),400,"Enter a whole number.");
        long n=Long.parseLong(v); require(n>=minimum && n<=maximum,400,"Number outside the permitted range."); return n;
    }
    public static BigDecimal price(String v) throws Rejected {
        if(v==null || v.isBlank()) return null;
        require(v.matches("[0-9]{1,8}(\\.[0-9]{1,2})?"),400,"Enter a nonnegative price with up to two decimal places.");
        return new BigDecimal(v).setScale(2);
    }
    public static LocalDate date(String v) throws Rejected {
        if(v==null || v.isBlank()) return null;
        try { LocalDate d=LocalDate.parse(v); require(d.getYear()>=1000&&d.getYear()<=9999,400,"Invalid date."); return d; }
        catch(DateTimeParseException e){throw new Rejected(400,"Invalid date.");}
    }
    public static LocalDateTime time(String v) throws Rejected {
        require(v!=null && v.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}(:[0-9]{2})?"),400,"Enter a valid class date and time.");
        try { LocalDateTime d=LocalDateTime.parse(v); require(d.getYear()>=1000,400,"Invalid class date and time."); return d; }
        catch(DateTimeParseException e){throw new Rejected(400,"Invalid class date and time.");}
    }
    public static int page(String v) { try {return Math.max(1,Math.min(100000,Integer.parseInt(v)));}catch(Exception e){return 1;} }
    private static String param(Map<String,String[]> p,String k) {String[] a=p.get(k);return a==null||a.length==0?"":a[0];}
    private static String id(Map<String,String[]> p,String k,int max) throws Rejected {String s=param(p,k);require(validId(s,max),400,"Invalid identifier.");return s;}
    private static String optionalId(String s,int max) throws Rejected {if(s.isBlank())return null;require(validId(s,max),400,"Invalid identifier.");return s;}
    private static void bind(PreparedStatement p,Object... args)throws SQLException {for(int i=0;i<args.length;i++)p.setObject(i+1,args[i]);}
    private static List<Map<String,Object>> rows(Connection c,String sql,Object... args)throws SQLException {
        try(PreparedStatement p=c.prepareStatement(sql)){bind(p,args);try(ResultSet r=p.executeQuery()){
            List<Map<String,Object>> result=new ArrayList<>(); ResultSetMetaData md=r.getMetaData();
            while(r.next()){Map<String,Object> row=new LinkedHashMap<>();for(int i=1;i<=md.getColumnCount();i++){Object v=r.getObject(i);row.put(md.getColumnLabel(i),v==null?"":v.toString());}result.add(row);}return result;}}
    }
    private static long count(Connection c,String sql,Object... args)throws SQLException {try(PreparedStatement p=c.prepareStatement(sql)){bind(p,args);try(ResultSet r=p.executeQuery()){r.next();return r.getLong(1);}}}
    private static int exec(Connection c,String sql,Object... args)throws SQLException {try(PreparedStatement p=c.prepareStatement(sql)){bind(p,args);return p.executeUpdate();}}
    private static void exists(Connection c,String sql,Object... args)throws SQLException,Rejected {require(!rows(c,sql,args).isEmpty(),404,"Record not available.");}
    private static String lessonScope(AuthenticatedUser u,String alias,List<Object> args) {
        if(teacher(u)){args.add(u.ownerId());return " AND "+alias+".teacher_id=?";}
        if(student(u)){args.add(u.ownerId());return " AND "+alias+".class_id=(SELECT class_id FROM student_info WHERE student_id=?)";}
        return "";
    }
    public Map<String,Object> view(AuthenticatedUser u,Map<String,String[]> p)throws SQLException,Rejected {
        require(read(u),403,"Course access denied."); Map<String,Object> out=new HashMap<>();out.put("canManageCourses",admin(u));out.put("canSelectCourses",student(u));
        String q=text(param(p,"q"),100,false), teacher=text(param(p,"teacher"),100,false), cl=text(param(p,"class_id"),6,false), book=text(param(p,"book"),100,false), day=text(param(p,"day"),10,false);
        out.put("q",q);out.put("teacherFilter",teacher);out.put("classFilter",cl);out.put("bookFilter",book);out.put("dayFilter",day);
        List<Object> args=new ArrayList<>(); String where=" WHERE 1=1";
        if(!q.isEmpty()){where+=" AND (LOCATE(?,co.course_id)>0 OR LOCATE(?,co.course_name)>0)";args.add(q);args.add(q);}
        if(!book.isEmpty()){where+=" AND (LOCATE(?,co.book_id)>0 OR LOCATE(?,b.book_name)>0)";args.add(book);args.add(book);}
        if(!admin(u)||!teacher.isEmpty()||!cl.isEmpty()||!day.isEmpty()){
            where+=" AND EXISTS(SELECT 1 FROM lesson_info l JOIN teacher_info t ON t.teacher_id=l.teacher_id WHERE l.course_id=co.course_id"+lessonScope(u,"l",args);
            if(!teacher.isEmpty()){where+=" AND (LOCATE(?,t.teacher_id)>0 OR LOCATE(?,t.teacher_name)>0)";args.add(teacher);args.add(teacher);}
            if(!cl.isEmpty()){where+=" AND l.class_id=?";args.add(cl);}
            if(!day.isEmpty()){where+=" AND DATE(l.class_time)=?";args.add(date(day));}where+=")";
        }
        String from=" FROM course_info co LEFT JOIN book_info b ON b.book_id=co.book_id";
        try(Connection c=DatabaseConnection.getConnection()){
            long total=count(c,"SELECT COUNT(*)"+from+where,args.toArray());long pages=Math.max(1,(total+PAGE_SIZE-1)/PAGE_SIZE);int pg=(int)Math.min(page(param(p,"page")),pages);
            out.put("total",total);out.put("pages",pages);out.put("pageNumber",pg);
            List<Object> data=new ArrayList<>(args);data.add(PAGE_SIZE);data.add((pg-1)*PAGE_SIZE);
            out.put("courses",rows(c,"SELECT co.*,b.book_name"+from+where+" ORDER BY co.course_id LIMIT ? OFFSET ?",data.toArray()));
            String selected=param(p,"id");
            if(!selected.isEmpty()){
                require(validId(selected,8),400,"Invalid course identifier."); List<Object> access=new ArrayList<>();access.add(selected);
                String detail=" WHERE co.course_id=?";
                if(!admin(u)) detail+=" AND EXISTS(SELECT 1 FROM lesson_info l WHERE l.course_id=co.course_id"+lessonScope(u,"l",access)+")";
                var records=rows(c,"SELECT co.*,b.book_name,b.price,b.publisher,b.publish_date,b.publish_edition,b.page_count"+from+detail,access.toArray());
                require(records.size()==1,404,"Course not available.");out.put("selected",records.get(0));
                List<Object> ls=new ArrayList<>();ls.add(selected);
                out.put("lessons",rows(c,"SELECT l.*,t.teacher_name,cl.class_name,DATE_FORMAT(l.class_time,'%Y-%m-%dT%H:%i:%s') AS form_time FROM lesson_info l JOIN teacher_info t ON t.teacher_id=l.teacher_id JOIN class_info cl ON cl.class_id=l.class_id WHERE l.course_id=?"+lessonScope(u,"l",ls)+" ORDER BY l.class_time,l.teacher_id,l.class_id",ls.toArray()));
                List<Object> es=new ArrayList<>();es.add(selected);String ew=" WHERE e.course_id=?";
                if(student(u)){ew+=" AND e.student_id=?";es.add(u.ownerId());}
                if(teacher(u)){ew+=" AND EXISTS(SELECT 1 FROM lesson_info l WHERE l.course_id=e.course_id AND l.class_id=s.class_id AND l.teacher_id=?)";es.add(u.ownerId());}
                var enrollment=rows(c,"SELECT e.*,s.student_name,s.class_id FROM course_selection e JOIN student_info s ON s.student_id=e.student_id"+ew+" ORDER BY e.student_id",es.toArray());
                out.put("selections",enrollment);out.put("selectionCount",enrollment.size());out.put("selectedBySelf",student(u)&&!enrollment.isEmpty());
            }
            if(student(u))out.put("mySelections",rows(c,"SELECT e.course_id,co.course_name,e.selected_at FROM course_selection e JOIN course_info co ON co.course_id=e.course_id WHERE e.student_id=? ORDER BY e.course_id",u.ownerId()));
            if(admin(u)){
                out.put("books",rows(c,"SELECT * FROM book_info ORDER BY book_id"));
                out.put("teachers",rows(c,"SELECT teacher_id,teacher_name FROM teacher_info ORDER BY teacher_id"));
                out.put("classes",rows(c,"SELECT class_id,class_name FROM class_info ORDER BY class_id"));
                String bookId=param(p,"edit_book");if(!bookId.isEmpty()){require(validId(bookId,16),400,"Invalid book identifier.");var b=rows(c,"SELECT * FROM book_info WHERE book_id=?",bookId);require(b.size()==1,404,"Book not available.");out.put("editBook",b.get(0));}
            }
        }
        return out;
    }
    private static void lockCourse(Connection c,String course)throws SQLException,Rejected {exists(c,"SELECT course_id FROM course_info WHERE course_id=? FOR UPDATE",course);}
    private static void checkLessonRemoval(Connection c,String course,String cl,String teacher,LocalDateTime time)throws SQLException,Rejected {
        rows(c,"SELECT student_id FROM student_info WHERE class_id=? ORDER BY student_id FOR UPDATE",cl);
        long other=count(c,"SELECT COUNT(*) FROM lesson_info WHERE course_id=? AND class_id=? AND NOT(teacher_id=? AND class_time=?)",course,cl,teacher,time);
        if(other==0){
            require(count(c,"SELECT COUNT(*) FROM grade_info g JOIN student_info s ON s.student_id=g.student_id WHERE g.course_id=? AND s.class_id=?",course,cl)==0,409,"This is the last assignment supporting existing grades.");
            require(count(c,"SELECT COUNT(*) FROM course_selection e JOIN student_info s ON s.student_id=e.student_id WHERE e.course_id=? AND s.class_id=?",course,cl)==0,409,"This is the last assignment supporting existing selections.");
        }
    }
    public String mutate(AuthenticatedUser u,Map<String,String[]> p)throws SQLException,Rejected {
        require(read(u),403,"Course access denied."); String action=param(p,"action");
        boolean selection=Set.of("select","withdraw").contains(action);
        require(admin(u)||(student(u)&&selection),403,"Course modification denied.");
        String course=null;
        try(Connection c=DatabaseConnection.getConnection()){
            c.setAutoCommit(false);try{
                // Coordinate changes with student profile maintenance and derived counts.
                rows(c,"SELECT college_id FROM college_info ORDER BY college_id FOR UPDATE");
                if(action.startsWith("book")){
                    String b=id(p,"book_id",16);
                    if(action.equals("bookDelete")){require(exec(c,"DELETE FROM book_info WHERE book_id=?",b)==1,404,"Book not found.");}
                    else if(Set.of("bookCreate","bookUpdate").contains(action)){
                        String name=text(param(p,"book_name"),100,true),publisher=text(param(p,"publisher"),100,false),edition=text(param(p,"publish_edition"),100,false),remark=text(param(p,"remark"),200,false);
                        BigDecimal price=price(param(p,"price"));LocalDate date=date(param(p,"publish_date"));String pages=param(p,"page_count");Long n=pages.isBlank()?null:number(pages,1,4294967295L);
                        if(action.equals("bookCreate"))exec(c,"INSERT INTO book_info(book_id,book_name,price,publish_date,publisher,publish_edition,page_count,remark) VALUES(?,?,?,?,?,?,?,?)",b,name,price,date,publisher,edition,n,remark);
                        else {exists(c,"SELECT book_id FROM book_info WHERE book_id=? FOR UPDATE",b);exec(c,"UPDATE book_info SET book_name=?,price=?,publish_date=?,publisher=?,publish_edition=?,page_count=?,remark=? WHERE book_id=?",name,price,date,publisher,edition,n,remark,b);}
                    }else throw new Rejected(400,"Unknown book action.");
                }else{
                    course=id(p,"course_id",8);
                    if(!action.equals("courseCreate"))lockCourse(c,course);
                    if(Set.of("courseCreate","courseUpdate").contains(action)){
                        String name=text(param(p,"course_name"),100,true),pre=text(param(p,"precourse"),100,false),remark=text(param(p,"remark"),200,false),book=optionalId(param(p,"book_id"),16);
                        long period=number(param(p,"period"),1,4294967295L),credit=number(param(p,"credit"),0,4294967295L);
                        if(book!=null)exists(c,"SELECT book_id FROM book_info WHERE book_id=?",book);
                        if(action.equals("courseCreate"))exec(c,"INSERT INTO course_info(course_id,course_name,precourse,period,credit,book_id,remark) VALUES(?,?,?,?,?,?,?)",course,name,pre,period,credit,book,remark);
                        else exec(c,"UPDATE course_info SET course_name=?,precourse=?,period=?,credit=?,book_id=?,remark=? WHERE course_id=?",name,pre,period,credit,book,remark,course);
                    }else if(action.equals("courseDelete")){
                        require(count(c,"SELECT COUNT(*) FROM grade_request WHERE course_id=?",course)==0,409,"Course has grade request history.");
                        require(exec(c,"DELETE FROM course_info WHERE course_id=?",course)==1,404,"Course not found.");course=null;
                    }else if(Set.of("lessonCreate","lessonUpdate","lessonDelete").contains(action)){
                        String oldTeacher=null,oldClass=null;LocalDateTime oldTime=null;
                        if(!action.equals("lessonCreate")){
                            oldTeacher=id(p,"old_teacher_id",16);oldClass=id(p,"old_class_id",6);oldTime=time(param(p,"old_class_time"));
                            exists(c,"SELECT teacher_id FROM lesson_info WHERE course_id=? AND teacher_id=? AND class_id=? AND class_time=? FOR UPDATE",course,oldTeacher,oldClass,oldTime);
                        }
                        if(action.equals("lessonDelete")){
                            checkLessonRemoval(c,course,oldClass,oldTeacher,oldTime);
                            exec(c,"DELETE FROM lesson_info WHERE course_id=? AND teacher_id=? AND class_id=? AND class_time=?",course,oldTeacher,oldClass,oldTime);
                        }else{
                            String teacherId=id(p,"teacher_id",16),cl=id(p,"class_id",6);LocalDateTime time=time(param(p,"class_time"));String remark=text(param(p,"remark"),200,false);
                            exists(c,"SELECT teacher_id FROM teacher_info WHERE teacher_id=?",teacherId);exists(c,"SELECT class_id FROM class_info WHERE class_id=? FOR UPDATE",cl);
                            long n=count(c,"SELECT COUNT(*) FROM student_info WHERE class_id=?",cl);
                            if(action.equals("lessonCreate"))exec(c,"INSERT INTO lesson_info(teacher_id,course_id,class_time,class_id,student_count,remark) VALUES(?,?,?,?,?,?)",teacherId,course,time,cl,n,remark);
                            else {if(!cl.equalsIgnoreCase(oldClass))checkLessonRemoval(c,course,oldClass,oldTeacher,oldTime);exec(c,"UPDATE lesson_info SET teacher_id=?,class_id=?,class_time=?,student_count=?,remark=? WHERE course_id=? AND teacher_id=? AND class_id=? AND class_time=?",teacherId,cl,time,n,remark,course,oldTeacher,oldClass,oldTime);}
                        }
                    }else if(selection){
                        String studentId=student(u)?u.ownerId():id(p,"student_id",16);
                        if(student(u)&&!param(p,"student_id").isEmpty())require(studentId.equals(param(p,"student_id")),403,"Only your own selections may be changed.");
                        exists(c,"SELECT student_id FROM student_info WHERE student_id=? FOR UPDATE",studentId);
                        if(action.equals("select")){
                            require(count(c,"SELECT COUNT(*) FROM student_info s JOIN lesson_info l ON l.class_id=s.class_id WHERE s.student_id=? AND l.course_id=?",studentId,course)>0,409,"Course is not offered to this student's class.");
                            exec(c,"INSERT INTO course_selection(student_id,course_id) VALUES(?,?)",studentId,course);
                        }else require(exec(c,"DELETE FROM course_selection WHERE student_id=? AND course_id=?",studentId,course)==1,404,"Selection not found.");
                    }else throw new Rejected(400,"Unknown course action.");
                }
                c.commit();return course;
            }catch(SQLException|Rejected|RuntimeException e){c.rollback();throw e;}
        }
    }
}
