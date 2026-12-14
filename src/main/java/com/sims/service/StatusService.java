package com.sims.service;

import com.sims.model.AuthenticatedUser;
import com.sims.util.DatabaseConnection;
import java.math.BigDecimal;
import java.sql.*;
import java.time.LocalDate;
import java.util.*;

/** Academic records, registration, graduation and student finance. */
public final class StatusService {
    public static final int PAGE_SIZE=6, BATCH_LIMIT=50;
    public static final List<String> STATES=List.of("ENROLLED","SUSPENDED","WITHDRAWN","GRADUATED","TRANSFERRED","EXPELLED");
    public static final List<String> DESTINATIONS=List.of("EMPLOYED","FURTHER_STUDY","SEEKING","OTHER","UNKNOWN");
    public static final class Rejected extends Exception {
        public final int status;
        public Rejected(int status,String message){super(message);this.status=status;}
    }
    private static void require(boolean ok,int status,String message)throws Rejected{if(!ok)throw new Rejected(status,message);}
    private static boolean has(AuthenticatedUser u,String type,String permission){return u!=null&&type.equals(u.accountType())&&u.hasPermission(permission);}
    public static boolean manage(AuthenticatedUser u){return has(u,"ADMINISTRATOR","status.manage");}
    public static boolean finance(AuthenticatedUser u){return has(u,"ADMINISTRATOR","finance.manage");}
    public static boolean teacher(AuthenticatedUser u){return has(u,"TEACHER","status.read.assigned");}
    public static boolean ownStatus(AuthenticatedUser u){return has(u,"STUDENT","status.read.self");}
    public static boolean ownFinance(AuthenticatedUser u){return has(u,"STUDENT","finance.read.self");}
    public static boolean read(AuthenticatedUser u){return manage(u)||finance(u)||teacher(u)||ownStatus(u)||ownFinance(u);}
    public static boolean validId(String s,int max){return s!=null&&s.length()<=max&&s.matches("[A-Za-z0-9_-]+");}
    public static String text(String s,int max,boolean mandatory)throws Rejected{s=s==null?"":s.strip();require(s.length()<=max&&(!mandatory||!s.isEmpty()),400,"Invalid or missing text field.");return s;}
    public static LocalDate date(String s,boolean required)throws Rejected{
        if(!required&&(s==null||s.isBlank()))return null;
        try{if(s==null||!s.matches("[0-9]{4}-[0-9]{2}-[0-9]{2}"))throw new IllegalArgumentException();LocalDate d=LocalDate.parse(s);if(d.getYear()<1000)throw new IllegalArgumentException();return d;}catch(RuntimeException e){throw new Rejected(400,"Invalid date.");}
    }
    public static void dates(LocalDate start,LocalDate end)throws Rejected{require(start==null||end==null||!end.isBefore(start),400,"Graduation cannot precede enrollment.");}
    public static BigDecimal amount(String s)throws Rejected{require(s!=null&&s.matches("[0-9]{1,8}(\\.[0-9]{1,2})?"),400,"Invalid monetary amount.");return new BigDecimal(s).setScale(2);}
    public static int page(String s){try{return Math.max(1,Math.min(100000,Integer.parseInt(s)));}catch(Exception e){return 1;}}
    public static List<String> batch(String[] a)throws Rejected{require(a!=null&&a.length>0&&a.length<=BATCH_LIMIT,400,"Select 1 to 50 records.");TreeSet<String> ids=new TreeSet<>();for(String s:a){require(validId(s,16)&&ids.add(s),400,"Invalid or duplicate identifier.");}return List.copyOf(ids);}
    private static String p(Map<String,String[]> m,String k){String[] a=m.get(k);return a==null||a.length==0||a[0]==null?"":a[0].strip();}
    private static String id(Map<String,String[]> m,String k,int max)throws Rejected{String s=p(m,k);require(validId(s,max),400,"Invalid identifier.");return s;}
    private static String newId(){return UUID.randomUUID().toString().replace("-","").substring(0,16);}
    private static void bind(PreparedStatement s,Object... a)throws SQLException{for(int i=0;i<a.length;i++)s.setObject(i+1,a[i]);}
    private static List<Map<String,Object>> rows(Connection c,String sql,Object... a)throws SQLException{
        try(PreparedStatement s=c.prepareStatement(sql)){bind(s,a);try(ResultSet r=s.executeQuery()){List<Map<String,Object>> out=new ArrayList<>();while(r.next()){Map<String,Object> m=new LinkedHashMap<>();for(int i=1;i<=r.getMetaData().getColumnCount();i++)m.put(r.getMetaData().getColumnLabel(i),r.getObject(i));out.add(m);}return out;}}
    }
    private static Map<String,Object> one(Connection c,String sql,int status,Object... a)throws SQLException,Rejected{var list=rows(c,sql,a);require(list.size()==1,status,"Record not available.");return list.get(0);}
    private static long count(Connection c,String sql,Object... a)throws SQLException{try(PreparedStatement s=c.prepareStatement(sql)){bind(s,a);try(ResultSet r=s.executeQuery()){r.next();return r.getLong(1);}}}
    private static int exec(Connection c,String sql,Object... a)throws SQLException{try(PreparedStatement s=c.prepareStatement(sql)){bind(s,a);return s.executeUpdate();}}
    private static String scope(AuthenticatedUser u,List<Object> args){if(manage(u)||finance(u))return "1=1";args.add(u.ownerId());return teacher(u)?"EXISTS (SELECT 1 FROM lesson_info l WHERE l.class_id=s.class_id AND l.teacher_id=?)":"s.student_id=?";}
    private static final String BASE=" FROM student_info s LEFT JOIN status_info st ON st.student_id=s.student_id ";
    public Map<String,Object> view(AuthenticatedUser u,Map<String,String[]> m)throws SQLException,Rejected{
        require(read(u),403,"Academic record access denied.");boolean status=manage(u)||teacher(u)||ownStatus(u), privateStatus=manage(u)||ownStatus(u), money=finance(u)||ownFinance(u);
        String q=text(p(m,"q"),100,false),classId=text(p(m,"class_id"),6,false),state=text(p(m,"state"),50,false),selected=p(m,"id");
        require(selected.isEmpty()||validId(selected,16),400,"Invalid student identifier.");require(status||state.isEmpty(),403,"Status permission required.");
        Map<String,Object> out=new HashMap<>();out.put("canManageStatus",manage(u));out.put("canManageFinance",finance(u));out.put("canReadStatus",status);out.put("privateStatus",privateStatus);out.put("canReadFinance",money);out.put("canApply",ownFinance(u));out.put("states",STATES);out.put("destinations",DESTINATIONS);out.put("q",q);out.put("classFilter",classId);out.put("stateFilter",state);
        try(Connection c=DatabaseConnection.getConnection()){
            c.setReadOnly(true);c.setAutoCommit(false);
            try{
                List<Object> args=new ArrayList<>();String w=" WHERE "+scope(u,args);
                if(!q.isEmpty()){w+=" AND (LOCATE(?,s.student_id)>0 OR LOCATE(?,s.student_name)>0)";args.add(q);args.add(q);}
                if(!classId.isEmpty()){w+=" AND s.class_id=?";args.add(classId);}
                if("ARCHIVED".equalsIgnoreCase(state)){w+=" AND st.archived_at IS NOT NULL";}else if(!state.isEmpty()){w+=" AND st.status_state=? AND st.archived_at IS NULL";args.add(state);}
                long total=count(c,"SELECT COUNT(*)"+BASE+w,args.toArray()),pages=Math.max(1,(total+PAGE_SIZE-1)/PAGE_SIZE);int current=(int)Math.min(page(p(m,"page")),pages);
                out.put("total",total);out.put("pages",pages);out.put("pageNumber",current);args.add(PAGE_SIZE);args.add((current-1)*PAGE_SIZE);
                String basic="s.student_id,s.student_name,s.class_id,s.college_id,s.major_id";
                String academic=",st.status_id,st.status_state,st.enrollment_date,st.graduation_date,st.degree,st.archived_at";
                out.put("records",rows(c,"SELECT "+basic+(status?academic:"")+BASE+w+" ORDER BY s.student_id LIMIT ? OFFSET ?",args.toArray()));
                if(manage(u)){
                    out.put("classes",rows(c,"SELECT class_id,class_name FROM class_info ORDER BY class_id"));
                    out.put("employment",rows(c,"SELECT s.college_id,YEAR(st.graduation_date) AS graduation_year,COUNT(*) AS graduates,SUM(CASE WHEN d.destination_type='EMPLOYED' THEN 1 ELSE 0 END) AS employed,ROUND(100.0*SUM(CASE WHEN d.destination_type='EMPLOYED' THEN 1 ELSE 0 END)/COUNT(*),2) AS employment_rate FROM status_info st JOIN student_info s ON s.student_id=st.student_id LEFT JOIN graduation_destination d ON d.status_id=st.status_id WHERE st.archived_at IS NULL AND st.graduation_date IS NOT NULL AND UPPER(st.status_state)='GRADUATED' GROUP BY s.college_id,YEAR(st.graduation_date) ORDER BY s.college_id,graduation_year"));
                }
                if(finance(u))out.put("reviewQueue",rows(c,"SELECT r.request_id,r.student_id,s.student_name,r.scholarship_name,r.request_state,r.created_at FROM scholarship_request r JOIN student_info s ON s.student_id=r.student_id WHERE r.request_state IN ('PENDING','REVIEWED') ORDER BY r.created_at,r.request_id LIMIT 100"));
                if(!selected.isEmpty()){
                    args=new ArrayList<>();String allowed=scope(u,args);args.add(selected);
                    var detail=one(c,"SELECT "+basic+(status?academic:"")+(privateStatus?",st.punishment,st.financial_aid,st.study_score,st.cet_score,st.remark,s.enrollment_date AS profile_enrollment_date,s.birthday,s.source":"")+BASE+" WHERE "+allowed+" AND s.student_id=?",404,args.toArray());out.put("selected",detail);
                    if(status&&detail.get("status_id")!=null){Object sid=detail.get("status_id");out.put("history",rows(c,"SELECT old_state,new_state,changed_at"+(privateStatus?",reason":"")+" FROM status_history WHERE status_id=? ORDER BY history_id DESC",sid));if(privateStatus){out.put("events",rows(c,"SELECT event_id,event_type,event_date,description FROM status_event WHERE status_id=? ORDER BY event_date DESC,event_id DESC",sid));out.put("destination",rows(c,"SELECT destination_type,destination_name FROM graduation_destination WHERE status_id=?",sid).stream().findFirst().orElse(null));}}
                    if(status&&GradeService.read(u)){
                        String g="SELECT g.course_id,co.course_name,g.score,co.credit,CASE WHEN g.score>=60 THEN co.credit ELSE 0 END AS earned_credit FROM grade_info g JOIN course_info co ON co.course_id=g.course_id WHERE g.student_id=?";
                        List<Object> ga=new ArrayList<>();ga.add(selected);if(teacher(u)){g+=" AND EXISTS (SELECT 1 FROM lesson_info l JOIN student_info s ON s.class_id=l.class_id WHERE s.student_id=g.student_id AND l.course_id=g.course_id AND l.teacher_id=?)";ga.add(u.ownerId());}
                        var grades=rows(c,g+" ORDER BY g.course_id",ga.toArray());out.put("grades",grades);out.put("credits",grades.stream().mapToLong(r->((Number)r.get("earned_credit")).longValue()).sum());out.put("showGrades",true);
                    }
                    if(money){out.put("moralReference",MoralService.scholarshipReference(c,u,selected));out.put("showMoralReference",MoralService.manage(u)||MoralService.own(u));out.put("tuition",rows(c,"SELECT * FROM tuition_info WHERE student_id=?",selected).stream().findFirst().orElse(null));out.put("scholarship",rows(c,"SELECT * FROM scholarship_info WHERE student_id=?",selected).stream().findFirst().orElse(null));out.put("requests",rows(c,"SELECT * FROM scholarship_request WHERE student_id=? ORDER BY request_id DESC",selected));}
                }
                c.commit();return out;
            }catch(SQLException|Rejected|RuntimeException e){c.rollback();throw e;}
        }
    }
    private static Map<String,Object> lockStudent(Connection c,String s)throws SQLException,Rejected{return one(c,"SELECT student_id,enrollment_date,class_id FROM student_info WHERE student_id=? FOR UPDATE",404,s);}
    private static Map<String,Object> lockStatus(Connection c,String s)throws SQLException,Rejected{return one(c,"SELECT * FROM status_info WHERE student_id=? FOR UPDATE",404,s);}
    private static void register(Connection c,String s,LocalDate d)throws SQLException,Rejected{var profile=lockStudent(c,s);require(count(c,"SELECT COUNT(*) FROM status_info WHERE student_id=?",s)==0,409,"Student already registered.");exec(c,"INSERT INTO status_info(status_id,student_id,status_state,enrollment_date) VALUES(?,?,'ENROLLED',?)",newId(),s,d==null?profile.get("enrollment_date"):d);}
    private static void removeStatus(Connection c,String s)throws SQLException,Rejected{
        var r=lockStatus(c,s);Object sid=r.get("status_id");require(r.get("archived_at")==null,409,"Academic record already archived.");
        if("WITHDRAWN".equalsIgnoreCase((String)r.get("status_state"))){exec(c,"UPDATE status_info SET archived_at=CURRENT_TIMESTAMP WHERE status_id=?",sid);return;}
        for(String table:List.of("status_history","status_event","graduation_destination"))require(count(c,"SELECT COUNT(*) FROM "+table+" WHERE status_id=?",sid)==0,409,"Academic history prevents deletion.");
        require(r.get("graduation_date")==null,409,"Graduation record prevents deletion.");
        for(String table:List.of("grade_info","tuition_info","scholarship_info","scholarship_request","user_account"))require(count(c,"SELECT COUNT(*) FROM "+table+" WHERE student_id=?",s)==0,409,"Related student records prevent deletion.");
        exec(c,"DELETE FROM status_info WHERE status_id=?",sid);
    }
    private static void activeStatus(Map<String,Object> r)throws Rejected{require(r.get("archived_at")==null,409,"Archived academic records are read-only.");}
    private static void award(Connection c,String s,String name,BigDecimal value,String type,String org,LocalDate d,String remark,Integer quota)throws SQLException{
        if(count(c,"SELECT COUNT(*) FROM scholarship_info WHERE student_id=?",s)==0)
            exec(c,"INSERT INTO scholarship_info(scholarship_id,student_id,scholarship_name,scholarship_quota,amount,scholarship_type,awarding_organization,award_date,remark) VALUES(?,?,?,?,?,?,?,?,?)",newId(),s,name,quota,value,type,org,d,remark);
        else exec(c,"UPDATE scholarship_info SET scholarship_name=?,scholarship_quota=?,amount=?,scholarship_type=?,awarding_organization=?,award_date=?,remark=? WHERE student_id=?",name,quota,value,type,org,d,remark,s);
    }
    public void mutate(AuthenticatedUser u,Map<String,String[]> m)throws SQLException,Rejected{
        String action=p(m,"action");require(switch(action){case "register","registerClass","update","deleteBatch","event","destination"->manage(u);case "tuition","deleteTuition","award","deleteAward","review","approve","reject"->finance(u);case "apply"->ownFinance(u);default->false;},403,"Operation not permitted.");
        try(Connection c=DatabaseConnection.getConnection()){c.setTransactionIsolation(Connection.TRANSACTION_READ_COMMITTED);c.setAutoCommit(false);try{
            if(action.equals("registerClass")){
                String cl=id(m,"class_id",6);one(c,"SELECT class_id FROM class_info WHERE class_id=?",404,cl);var list=rows(c,"SELECT s.student_id FROM student_info s LEFT JOIN status_info st ON st.student_id=s.student_id WHERE s.class_id=? AND st.status_id IS NULL ORDER BY s.student_id LIMIT 51",cl);require(!list.isEmpty()&&list.size()<=BATCH_LIMIT,400,"Class registration requires 1 to 50 unregistered students.");LocalDate d=date(p(m,"enrollment_date"),false);for(var r:list){String s=(String)r.get("student_id");require(cl.equals(lockStudent(c,s).get("class_id")),409,"Class membership changed. Retry registration.");register(c,s,d);}
            }else if(action.equals("deleteBatch")){
                require("DELETE".equals(p(m,"confirm")),400,"Type DELETE to confirm.");for(String s:batch(m.get("keys"))){lockStudent(c,s);removeStatus(c,s);}
            }else if(action.equals("review")||action.equals("approve")||action.equals("reject")){
                String key=p(m,"request_id");require(key.matches("[1-9][0-9]{0,17}"),400,"Invalid request identifier.");long rid=Long.parseLong(key);var first=one(c,"SELECT student_id FROM scholarship_request WHERE request_id=?",404,rid);String s=(String)first.get("student_id");lockStudent(c,s);var r=one(c,"SELECT * FROM scholarship_request WHERE request_id=? FOR UPDATE",404,rid);String state=(String)r.get("request_state");String decision=text(p(m,"decision"),200,true);
                if(action.equals("review")){
                    require("PENDING".equals(state),409,"Only pending applications can be reviewed.");
                    exec(c,"UPDATE scholarship_request SET request_state='REVIEWED',review_note=?,reviewed_at=CURRENT_TIMESTAMP,reviewed_by=? WHERE request_id=?",decision,u.accountId(),rid);
                }else{
                    require(action.equals("approve")?"REVIEWED".equals(state):Set.of("PENDING","REVIEWED").contains(state),409,"Application must be reviewed before approval or is already decided.");String awardId=null;
                    if(action.equals("approve")){require(count(c,"SELECT COUNT(*) FROM scholarship_info WHERE student_id=?",s)==0,409,"Student already has an award.");awardId=newId();exec(c,"INSERT INTO scholarship_info(scholarship_id,student_id,scholarship_name,amount,award_date,remark) VALUES(?,?,?,?,CURRENT_DATE,?)",awardId,s,r.get("scholarship_name"),amount(p(m,"amount")),decision);}
                    exec(c,"UPDATE scholarship_request SET request_state=?,decision=?,scholarship_id=?,decided_at=CURRENT_TIMESTAMP,decided_by=? WHERE request_id=?",action.equals("approve")?"APPROVED":"REJECTED",decision,awardId,u.accountId(),rid);
                }
            }else{
                String s=action.equals("apply")?u.ownerId():id(m,"student_id",16);if(action.equals("apply"))require(p(m,"student_id").isEmpty()||s.equals(p(m,"student_id")),403,"Cannot apply for another student.");lockStudent(c,s);
                switch(action){
                    case "register" -> register(c,s,date(p(m,"enrollment_date"),false));
                    case "update" -> {var r=lockStatus(c,s);activeStatus(r);String old=(String)r.get("status_state"),state=text(p(m,"status_state"),50,true);require(STATES.contains(state)||old.equals(state),400,"Invalid academic state.");LocalDate start=date(p(m,"enrollment_date"),false),end=date(p(m,"graduation_date"),false);dates(start,end);require(!"GRADUATED".equalsIgnoreCase(state)||end!=null,400,"Graduation date required.");require(!"GRADUATED".equalsIgnoreCase(state)||!end.isAfter(LocalDate.now()),400,"Graduation date cannot be in the future.");require(end==null||"GRADUATED".equalsIgnoreCase(state)||(old.equals(state)&&Objects.equals(end.toString(),String.valueOf(r.get("graduation_date")))),400,"Only graduates may have a new graduation date.");require("GRADUATED".equalsIgnoreCase(state)||count(c,"SELECT COUNT(*) FROM graduation_destination WHERE status_id=?",r.get("status_id"))==0,409,"Graduation destination prevents state reversal.");String degree=text(p(m,"degree"),100,false);String reason=old.equals(state)?null:text(p(m,"reason"),200,true);
                        exec(c,"UPDATE status_info SET status_state=?,enrollment_date=?,graduation_date=?,degree=?,punishment=?,financial_aid=?,study_score=?,cet_score=?,remark=? WHERE student_id=?",state,start,end,degree,text(p(m,"punishment"),100,false),text(p(m,"financial_aid"),100,false),text(p(m,"study_score"),100,false),text(p(m,"cet_score"),100,false),text(p(m,"remark"),200,false),s);
                        if(reason!=null)exec(c,"INSERT INTO status_history(status_id,old_state,new_state,reason,changed_by) VALUES(?,?,?,?,?)",r.get("status_id"),old,state,reason,u.accountId());}
                    case "event" -> {var r=lockStatus(c,s);activeStatus(r);String type=p(m,"event_type");require(Set.of("REWARD","PUNISHMENT").contains(type),400,"Invalid event type.");exec(c,"INSERT INTO status_event(status_id,event_type,event_date,description) VALUES(?,?,?,?)",r.get("status_id"),type,date(p(m,"event_date"),true),text(p(m,"description"),200,true));}
                    case "destination" -> {var r=lockStatus(c,s);activeStatus(r);require("GRADUATED".equalsIgnoreCase((String)r.get("status_state"))&&r.get("graduation_date")!=null,409,"Graduation record required.");String type=p(m,"destination_type");require(DESTINATIONS.contains(type),400,"Invalid destination type.");exec(c,"INSERT INTO graduation_destination(status_id,destination_type,destination_name) VALUES(?,?,?) ON DUPLICATE KEY UPDATE destination_type=VALUES(destination_type),destination_name=VALUES(destination_name),recorded_at=CURRENT_TIMESTAMP",r.get("status_id"),type,text(p(m,"destination_name"),200,"EMPLOYED".equals(type)||"FURTHER_STUDY".equals(type)));}
                    case "tuition" -> {BigDecimal value=amount(p(m,"amount"));LocalDate d=date(p(m,"payment_date"),true);String remark=text(p(m,"remark"),200,false);
                        if(count(c,"SELECT COUNT(*) FROM tuition_info WHERE student_id=?",s)==0)exec(c,"INSERT INTO tuition_info(tuition_id,student_id,amount,payment_date,remark) VALUES(?,?,?,?,?)",newId(),s,value,d,remark);
                        else exec(c,"UPDATE tuition_info SET amount=?,payment_date=?,remark=? WHERE student_id=?",value,d,remark,s);}

                    case "deleteTuition" -> {require("DELETE".equals(p(m,"confirm")),400,"Type DELETE to confirm.");require(exec(c,"DELETE FROM tuition_info WHERE student_id=?",s)==1,404,"Tuition record not available.");}
                    case "award" -> {String q=p(m,"scholarship_quota");require(q.isEmpty()||q.matches("[0-9]{1,9}"),400,"Invalid quota.");require(count(c,"SELECT COUNT(*) FROM scholarship_request WHERE student_id=? AND request_state IN ('PENDING','REVIEWED')",s)==0,409,"Decide the pending application first.");award(c,s,text(p(m,"scholarship_name"),50,true),amount(p(m,"amount")),text(p(m,"scholarship_type"),100,false),text(p(m,"awarding_organization"),100,false),date(p(m,"award_date"),false),text(p(m,"remark"),200,false),q.isEmpty()?null:Integer.valueOf(q));}
                    case "deleteAward" -> {require("DELETE".equals(p(m,"confirm")),400,"Type DELETE to confirm.");require(exec(c,"DELETE FROM scholarship_info WHERE student_id=?",s)==1,404,"Award not available.");}
                    case "apply" -> {require(count(c,"SELECT COUNT(*) FROM scholarship_info WHERE student_id=?",s)==0,409,"Student already has an award.");require(count(c,"SELECT COUNT(*) FROM scholarship_request WHERE student_id=? AND request_state IN ('PENDING','REVIEWED','APPROVED')",s)==0,409,"An active application exists.");exec(c,"INSERT INTO scholarship_request(student_id,scholarship_name,reason) VALUES(?,?,?)",s,text(p(m,"scholarship_name"),50,true),text(p(m,"reason"),200,true));}
                    default -> throw new Rejected(400,"Unknown operation.");
                }
            }c.commit();
        }catch(SQLException|Rejected|RuntimeException e){c.rollback();throw e;}}
    }
}
