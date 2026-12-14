package com.sims.service;

import com.sims.model.AuthenticatedUser;
import com.sims.util.DatabaseConnection;
import java.math.BigDecimal;
import java.sql.*;
import java.util.*;

/** Grade queries, transactional entry and review workflows. */
public final class GradeService {
    public static final int PAGE_SIZE=6;
    public static final class Rejected extends Exception {
        public final int status;
        public Rejected(int status,String message){super(message);this.status=status;}
    }
    public record Entry(String student,String course,BigDecimal score,String remark) {}
    private static void require(boolean ok,int status,String msg)throws Rejected{if(!ok)throw new Rejected(status,msg);}
    private static boolean has(AuthenticatedUser u,String type,String permission){return u!=null&&type.equals(u.accountType())&&u.hasPermission(permission);}
    public static boolean admin(AuthenticatedUser u){return has(u,"ADMINISTRATOR","grade.manage");}
    public static boolean teacher(AuthenticatedUser u){return has(u,"TEACHER","grade.read.assigned");}
    public static boolean writer(AuthenticatedUser u){return teacher(u)&&u.hasPermission("grade.write.assigned");}
    public static boolean student(AuthenticatedUser u){return has(u,"STUDENT","grade.read.self");}
    public static boolean read(AuthenticatedUser u){return admin(u)||teacher(u)||student(u);}
    public static BigDecimal score(String value)throws Rejected{
        require(value!=null&&value.matches("[0-9]{1,3}(\\.[0-9]{1,2})?"),400,"Enter a score with up to two decimal places.");
        BigDecimal n=new BigDecimal(value);require(n.compareTo(BigDecimal.ZERO)>=0&&n.compareTo(new BigDecimal("100"))<=0,400,"Score must be between 0 and 100.");return n.setScale(2);
    }
    public static boolean validId(String value,int max){return value!=null&&value.length()<=max&&value.matches("[A-Za-z0-9_-]+");}
    public static String text(String value,boolean required)throws Rejected{String s=value==null?"":value.strip();require(s.length()<=200&&(!required||!s.isEmpty()),400,"Enter a valid description of up to 200 characters.");return s;}
    public static Entry entry(String s,String c,String n,String r)throws Rejected{require(validId(s,16)&&validId(c,8),400,"Invalid student or course identifier.");return new Entry(s,c,score(n),text(r,false));}
    public static int page(String value){try{return Math.max(1,Math.min(100000,Integer.parseInt(value)));}catch(Exception e){return 1;}}
    public static boolean withinWindow(long seconds){return seconds>=0&&seconds<=604800;}
    private static List<Map<String,Object>> rows(Connection c,String sql,Object... args)throws SQLException{
        try(PreparedStatement p=c.prepareStatement(sql)){bind(p,args);try(ResultSet r=p.executeQuery()){List<Map<String,Object>> list=new ArrayList<>();while(r.next()){Map<String,Object> row=new LinkedHashMap<>();for(int i=1;i<=r.getMetaData().getColumnCount();i++)row.put(r.getMetaData().getColumnLabel(i),r.getObject(i));list.add(row);}return list;}}
    }
    private static void bind(PreparedStatement p,Object... args)throws SQLException{for(int i=0;i<args.length;i++)p.setObject(i+1,args[i]);}
    private static int exec(Connection c,String sql,Object... args)throws SQLException{try(PreparedStatement p=c.prepareStatement(sql)){bind(p,args);return p.executeUpdate();}}
    private static Map<String,Object> one(Connection c,String sql,Object... args)throws SQLException,Rejected{var l=rows(c,sql,args);require(!l.isEmpty(),404,"Record not available.");return l.get(0);}
    private static boolean assigned(Connection c,AuthenticatedUser u,String s,String course)throws SQLException{
        return !rows(c,"SELECT 1 FROM student_info s JOIN lesson_info l ON l.class_id=s.class_id WHERE s.student_id=? AND l.course_id=? AND l.teacher_id=? LIMIT 1",s,course,u.ownerId()).isEmpty();
    }
    private static void permittedEntry(Connection c,AuthenticatedUser u,Entry e)throws SQLException,Rejected{
        require(admin(u)||writer(u),403,"Grade entry is not permitted.");
        one(c,"SELECT student_id FROM student_info WHERE student_id=? FOR UPDATE",e.student());
        require(admin(u)||assigned(c,u,e.student(),e.course()),404,"Teaching assignment not available.");
        require(!rows(c,"SELECT 1 FROM student_info s JOIN lesson_info l ON l.class_id=s.class_id WHERE s.student_id=? AND l.course_id=? LIMIT 1",e.student(),e.course()).isEmpty(),400,"No course assignment for this student.");
    }
    public void insert(AuthenticatedUser u,List<Entry> entries)throws SQLException,Rejected{
        require(entries!=null&&!entries.isEmpty()&&entries.size()<=200,400,"Enter between 1 and 200 grades.");
        try(Connection c=DatabaseConnection.getConnection()){c.setAutoCommit(false);try{
            for(Entry e:entries){permittedEntry(c,u,e);exec(c,"INSERT INTO grade_info(student_id,course_id,score,transfer_date,remark) VALUES(?,?,?,CURRENT_TIMESTAMP,?)",e.student(),e.course(),e.score(),e.remark());}
            c.commit();}catch(SQLException|Rejected|RuntimeException e){c.rollback();throw e;}}
    }
    public Map<String,Object> view(AuthenticatedUser u,Map<String,String[]> params)throws SQLException,Rejected{
        require(read(u),403,"Grade access denied.");
        Map<String,Object> out=new HashMap<>();List<Object> args=new ArrayList<>();String where=" WHERE 1=1";
        if(student(u)){where+=" AND g.student_id=?";args.add(u.ownerId());}
        if(teacher(u)){where+=" AND EXISTS(SELECT 1 FROM lesson_info l WHERE l.class_id=s.class_id AND l.course_id=g.course_id AND l.teacher_id=?)";args.add(u.ownerId());}
        for(String col:List.of("student_id","course_id","class_id")){String v=param(params,col);if(!v.isBlank()){require(validId(v,col.equals("student_id")?16:col.equals("course_id")?8:6),400,"Invalid filter.");where+=" AND "+(col.equals("class_id")?"s.":"g.")+col+"=?";args.add(v);}out.put(col,v);}
        String term=param(params,"term");out.put("term",term);
        if(!term.isBlank()){require(term.matches("[0-9]{4}-[12]"),400,"Use YYYY-1 or YYYY-2.");int y=Integer.parseInt(term.substring(0,4));boolean first=term.endsWith("1");require(y>=1900&&y<=9998,400,"Invalid academic year.");where+=" AND g.transfer_date>=? AND g.transfer_date<?";args.add(first?y+"-09-01":(y+1)+"-02-01");args.add(first?(y+1)+"-02-01":(y+1)+"-09-01");}
        String from=" FROM grade_info g JOIN student_info s ON s.student_id=g.student_id JOIN course_info co ON co.course_id=g.course_id";
        try(Connection c=DatabaseConnection.getConnection()){
            long count=((Number)one(c,"SELECT COUNT(*) AS n"+from+where,args.toArray()).get("n")).longValue();long pages=Math.max(1,(count+5)/6);int p=(int)Math.min(page(param(params,"page")),pages);args.add(PAGE_SIZE);args.add((p-1)*PAGE_SIZE);
            out.put("grades",rows(c,"SELECT g.*,s.student_name,s.class_id,co.course_name"+from+where+" ORDER BY g.student_id,g.course_id LIMIT ? OFFSET ?",args.toArray()));out.put("total",count);out.put("pageNumber",p);out.put("pages",pages);out.put("canAdmin",admin(u));out.put("canEnter",admin(u)||writer(u));out.put("canCorrect",writer(u));out.put("canReview",student(u));out.put("canReport",writer(u));
            String requestSql="SELECT r.* FROM grade_request r";
            out.put("requests",admin(u)?rows(c,requestSql+" ORDER BY request_id DESC LIMIT 200"):student(u)?rows(c,requestSql+" WHERE requester_id=? AND student_id=? ORDER BY request_id DESC LIMIT 200",u.accountId(),u.ownerId()):rows(c,requestSql+" WHERE requester_id=? OR reviewer_id=? ORDER BY request_id DESC LIMIT 200",u.accountId(),u.ownerId()));
            if(admin(u))out.put("teachers",rows(c,"SELECT teacher_id,teacher_name FROM teacher_info ORDER BY teacher_id"));
        }return out;
    }
    private static String param(Map<String,String[]> m,String k){String[] a=m.get(k);return a==null||a.length==0?"":a[0].strip();}
    public void mutate(AuthenticatedUser u,Map<String,String[]> p)throws SQLException,Rejected{
        String action=param(p,"action"),s=param(p,"student_id"),course=param(p,"course_id");
        require(switch(action){case "create","import"->admin(u)||writer(u);case "delete","deleteBatch","approve","reject","assign","resolve"->admin(u);case "correct","report"->writer(u);case "review"->student(u);default->false;},403,"Grade operation not permitted.");
        if(action.equals("create")){insert(u,List.of(entry(s,course,param(p,"score"),param(p,"remark"))));return;}
        require(read(u),403,"Grade access denied.");
        if(action.equals("deleteBatch")){require(admin(u),403,"Administrator permission required.");String[] keys=p.get("keys");require(keys!=null&&keys.length>0&&keys.length<=200,400,"Select grades to delete.");try(Connection c=DatabaseConnection.getConnection()){c.setAutoCommit(false);try{for(String key:new TreeSet<>(Arrays.asList(keys))){String[] pair=key.split(":",-1);require(pair.length==2&&validId(pair[0],16)&&validId(pair[1],8),400,"Invalid grade key.");one(c,"SELECT student_id FROM grade_info WHERE student_id=? AND course_id=? FOR UPDATE",pair[0],pair[1]);noPending(c,pair[0],pair[1]);exec(c,"DELETE FROM grade_info WHERE student_id=? AND course_id=?",pair[0],pair[1]);}c.commit();}catch(SQLException|Rejected|RuntimeException e){c.rollback();throw e;}}return;}
        try(Connection c=DatabaseConnection.getConnection()){c.setAutoCommit(false);try{
            Map<String,Object> r=null;long id=0;
            if(Set.of("approve","reject","assign","report","resolve").contains(action)){
                try{id=Long.parseLong(param(p,"request_id"));}catch(Exception e){throw new Rejected(400,"Invalid request identifier.");}
                r=one(c,"SELECT * FROM grade_request WHERE request_id=?",id);s=(String)r.get("student_id");course=(String)r.get("course_id");
            }
            require(validId(s,16)&&validId(course,8),400,"Invalid grade identifier.");
            one(c,"SELECT student_id FROM student_info WHERE student_id=? FOR UPDATE",s);
            Map<String,Object> g=one(c,"SELECT *,TIMESTAMPDIFF(SECOND,transfer_date,CURRENT_TIMESTAMP) AS elapsed FROM grade_info WHERE student_id=? AND course_id=? FOR UPDATE",s,course);
            if(r!=null)r=one(c,"SELECT * FROM grade_request WHERE request_id=? FOR UPDATE",id);
            if(action.equals("delete")){require(admin(u),403,"Deletion is restricted to administrators.");noPending(c,s,course);exec(c,"DELETE FROM grade_info WHERE student_id=? AND course_id=?",s,course);}
            else if(action.equals("correct")||action.equals("review")){
                boolean correction=action.equals("correct");require(correction?writer(u):student(u),403,"Request not permitted.");
                require(correction?assigned(c,u,s,course):u.ownerId().equals(s),404,"Grade not available.");
                if(correction)require(g.get("elapsed") instanceof Number&&withinWindow(((Number)g.get("elapsed")).longValue()),409,"The seven-day correction window has closed.");
                noPending(c,s,course);exec(c,"INSERT INTO grade_request(student_id,course_id,request_type,requester_id,old_score,old_transfer_date,proposed_score,reason) VALUES(?,?,?,?,?,?,?,?)",s,course,correction?"CORRECTION":"REVIEW",u.accountId(),g.get("score"),g.get("transfer_date"),correction?score(param(p,"score")):null,text(param(p,"reason"),true));
            }else if(r!=null){
                String state=(String)r.get("request_state"),type=(String)r.get("request_type");
                if(action.equals("report")){
                    require(writer(u)&&u.ownerId().equals(r.get("reviewer_id")),403,"Review is not assigned to this account.");require(state.equals("ASSIGNED")&&type.equals("REVIEW")&&r.get("review_result")==null,409,"Review is not assigned or has already been reported.");
                    String result=text(param(p,"decision"),true);String proposed=param(p,"score");exec(c,"UPDATE grade_request SET review_result=?,review_score=? WHERE request_id=? AND review_result IS NULL",result,proposed.isBlank()?null:score(proposed),id);
                }else{
                    require(admin(u),403,"Administrator decision required.");String decision=text(param(p,"decision"),true);
                    if(action.equals("assign")){require(type.equals("REVIEW")&&state.equals("PENDING"),409,"Review is not pending.");String reviewer=param(p,"reviewer_id");one(c,"SELECT a.teacher_id FROM user_account a WHERE a.teacher_id=? AND a.enabled=1 AND a.account_type='TEACHER' AND EXISTS(SELECT 1 FROM role_permission p WHERE p.role_id=a.role_id AND p.permission_id='grade.write.assigned') AND EXISTS(SELECT 1 FROM role_permission p WHERE p.role_id=a.role_id AND p.permission_id='grade.read.assigned')",reviewer);exec(c,"UPDATE grade_request SET request_state='ASSIGNED',reviewer_id=?,decision=?,assigned_by=? WHERE request_id=?",reviewer,decision,u.accountId(),id);}
                    else if(action.equals("reject")){require(state.equals("PENDING")||state.equals("ASSIGNED"),409,"Request already decided.");finish(c,id,"REJECTED",decision,u.accountId());}
                    else if(action.equals("approve")||action.equals("resolve")){
                        boolean correction=action.equals("approve");require(correction?type.equals("CORRECTION")&&state.equals("PENDING"):type.equals("REVIEW")&&state.equals("ASSIGNED")&&r.get("review_result")!=null,409,"Request not ready for decision.");
                        require(Objects.equals(g.get("score"),r.get("old_score"))&&Objects.equals(g.get("transfer_date"),r.get("old_transfer_date")),409,"Grade changed since request submission.");
                        Object replacement=correction?r.get("proposed_score"):r.get("review_score");if(replacement!=null)exec(c,"UPDATE grade_info SET score=? WHERE student_id=? AND course_id=?",replacement,s,course);finish(c,id,correction?"APPROVED":"RESOLVED",decision,u.accountId());
                    }
                }
            }else throw new Rejected(400,"Unknown grade operation.");
            c.commit();}catch(SQLException|Rejected|RuntimeException e){c.rollback();throw e;}}
    }
    private static void noPending(Connection c,String s,String course)throws SQLException,Rejected{require(rows(c,"SELECT request_id FROM grade_request WHERE student_id=? AND course_id=? AND request_state IN ('PENDING','ASSIGNED')",s,course).isEmpty(),409,"An active request already exists.");}
    private static void finish(Connection c,long id,String state,String decision,long actor)throws SQLException{exec(c,"UPDATE grade_request SET request_state=?,decision=?,decided_at=CURRENT_TIMESTAMP,decided_by=? WHERE request_id=?",state,decision,actor,id);}
}
