package com.sims.service;

import com.sims.model.AuthenticatedUser;
import com.sims.util.DatabaseConnection;
import java.math.BigDecimal;
import java.sql.*;
import java.util.*;

/** Maintains residence records, monthly ratings and consent-based room exchanges. */
public final class DormitoryService {
    public static final int PAGE_SIZE = 6;
    public static final class Rejected extends Exception {
        public final int status;
        public Rejected(int status,String message){super(message);this.status=status;}
    }
    private static void require(boolean ok,int status,String message)throws Rejected{if(!ok)throw new Rejected(status,message);}
    private static boolean has(AuthenticatedUser u,String type,String permission){return u!=null&&type.equals(u.accountType())&&u.hasPermission(permission);}
    public static boolean manage(AuthenticatedUser u){return has(u,"ADMINISTRATOR","organization.manage");}
    public static boolean assign(AuthenticatedUser u){return has(u,"ADMINISTRATOR","student.manage");}
    public static boolean teacher(AuthenticatedUser u){return has(u,"TEACHER","student.read.assigned");}
    public static boolean student(AuthenticatedUser u){return has(u,"STUDENT","student.read.self");}
    public static boolean read(AuthenticatedUser u){return manage(u)||assign(u)||teacher(u)||student(u);}
    public static boolean validId(String s,int max){return s!=null&&s.length()<=max&&s.matches("[A-Za-z0-9_-]+");}
    public static String text(String s,int max,boolean mandatory)throws Rejected{s=s==null?"":s.strip();require(s.length()<=max&&(!mandatory||!s.isEmpty()),400,"Invalid or missing text field.");return s;}
    public static BigDecimal decimal(String s,boolean rating)throws Rejected{
        if(!rating&&(s==null||s.isBlank()))return null;
        require(s!=null&&s.matches("[0-9]{1,6}(\\.[0-9]{1,2})?"),400,"Invalid numeric value.");
        BigDecimal n=new BigDecimal(s);require(rating?n.compareTo(new BigDecimal("100"))<=0:n.signum()>0,400,"Numeric value out of range.");return n;
    }
    public static boolean eligible(BigDecimal score){return score!=null&&score.compareTo(new BigDecimal("80"))>=0&&score.compareTo(new BigDecimal("100"))<=0;}
    public static int page(String s){try{return Math.max(1,Math.min(100000,Integer.parseInt(s)));}catch(NumberFormatException e){return 1;}}
    private static String p(Map<String,String[]> m,String k){String[] a=m.get(k);return a==null||a.length==0||a[0]==null?"":a[0].strip();}
    private static String id(Map<String,String[]> m,String k,int max)throws Rejected{String s=p(m,k);require(validId(s,max),400,"Invalid record identifier.");return s;}
    private static void bind(PreparedStatement s,Object... a)throws SQLException{for(int i=0;i<a.length;i++)s.setObject(i+1,a[i]);}
    private static List<Map<String,Object>> rows(Connection c,String sql,Object... a)throws SQLException{
        try(PreparedStatement s=c.prepareStatement(sql)){bind(s,a);try(ResultSet r=s.executeQuery()){List<Map<String,Object>> out=new ArrayList<>();while(r.next()){Map<String,Object> m=new LinkedHashMap<>();for(int i=1;i<=r.getMetaData().getColumnCount();i++)m.put(r.getMetaData().getColumnLabel(i),r.getObject(i));out.add(m);}return out;}}
    }
    private static Map<String,Object> one(Connection c,String sql,int status,Object... a)throws SQLException,Rejected{var list=rows(c,sql,a);require(list.size()==1,status,"Record not available.");return list.get(0);}
    private static long count(Connection c,String sql,Object... a)throws SQLException{try(PreparedStatement s=c.prepareStatement(sql)){bind(s,a);try(ResultSet r=s.executeQuery()){r.next();return r.getLong(1);}}}
    private static void exec(Connection c,String sql,Object... a)throws SQLException{try(PreparedStatement s=c.prepareStatement(sql)){bind(s,a);s.executeUpdate();}}
    private static String visible(AuthenticatedUser u,List<Object> a,String alias){
        if(manage(u)||assign(u))return "1=1";
        a.add(u.ownerId());return student(u)?alias+".student_id=?":"EXISTS (SELECT 1 FROM lesson_info l WHERE l.class_id="+alias+".class_id AND l.teacher_id=?)";
    }
    private static String scope(AuthenticatedUser u,List<Object> a){return manage(u)||assign(u)?"1=1":"EXISTS (SELECT 1 FROM student_info s WHERE s.dormitory_id=d.dormitory_id AND "+visible(u,a,"s")+")";}
    private static final String MONTH="CAST(DATE_FORMAT(CURRENT_DATE,'%Y-%m-01') AS DATE)";
    public Map<String,Object> view(AuthenticatedUser u,Map<String,String[]> m)throws SQLException,Rejected{
        require(read(u),403,"Access denied.");String q=text(p(m,"q"),100,false),building=text(p(m,"building"),20,false),room=text(p(m,"room"),20,false),member=text(p(m,"member"),100,false),selected=p(m,"id");
        require(selected.isEmpty()||validId(selected,5),400,"Invalid room identifier.");
        Map<String,Object> out=new HashMap<>();out.put("canManageDorms",manage(u));out.put("canAssignDorms",assign(u));out.put("isStudent",student(u));out.put("q",q);out.put("building",building);out.put("room",room);out.put("member",member);
        try(Connection c=DatabaseConnection.getConnection()){
            c.setReadOnly(true);c.setAutoCommit(false);
            try{
                List<Object> a=new ArrayList<>();String w=" WHERE "+scope(u,a);
                if(!q.isEmpty()){w+=" AND (LOCATE(?,d.dormitory_id)>0 OR LOCATE(?,d.dormitory_address)>0)";a.add(q);a.add(q);}
                if(!building.isEmpty()){w+=" AND d.building_number=?";a.add(building);}
                if(!room.isEmpty()){w+=" AND d.room_number=?";a.add(room);}
                if(!member.isEmpty()){w+=" AND EXISTS (SELECT 1 FROM student_info s WHERE s.dormitory_id=d.dormitory_id AND "+visible(u,a,"s")+" AND (LOCATE(?,s.student_id)>0 OR LOCATE(?,s.student_name)>0))";a.add(member);a.add(member);}
                long total=count(c,"SELECT COUNT(*) FROM dormitory_info d"+w,a.toArray()), pages=Math.max(1,(total+PAGE_SIZE-1)/PAGE_SIZE);int current=(int)Math.min(page(p(m,"page")),pages);
                out.put("total",total);out.put("pages",pages);out.put("pageNumber",current);a.add(PAGE_SIZE);a.add((current-1)*PAGE_SIZE);
                out.put("dorms",rows(c,"SELECT d.* FROM dormitory_info d"+w+" ORDER BY d.dormitory_id LIMIT ? OFFSET ?",a.toArray()));
                if(!selected.isEmpty()){
                    a=new ArrayList<>();String s=scope(u,a);a.add(selected);var d=one(c,"SELECT d.* FROM dormitory_info d WHERE "+s+" AND d.dormitory_id=?",404,a.toArray());out.put("selected",d);
                    a=new ArrayList<>();a.add(d.get("dormitory_id"));String vis=visible(u,a,"s");out.put("members",rows(c,"SELECT s.student_id,s.student_name,s.class_id FROM student_info s WHERE s.dormitory_id=? AND "+vis+" ORDER BY s.student_id",a.toArray()));
                    if(manage(u)||student(u))out.put("ratings",rows(c,"SELECT rating_month,score,remark FROM dormitory_rating WHERE dormitory_id=? ORDER BY rating_month DESC",d.get("dormitory_id")));
                    if(manage(u)||student(u)){var rating=rows(c,"SELECT score FROM dormitory_rating WHERE dormitory_id=? AND rating_month="+MONTH,d.get("dormitory_id"));if(!rating.isEmpty())out.put("currentRating",rating.get(0).get("score"));}
                }
                if(assign(u))out.put("roomOptions",rows(c,"SELECT dormitory_id,building_number,room_number FROM dormitory_info ORDER BY dormitory_id"));
                if(student(u)){var mine=one(c,"SELECT dormitory_id FROM student_info WHERE student_id=?",404,u.ownerId());out.put("ownRoom",mine.get("dormitory_id"));}
                String rq="SELECT r.*, (SELECT score FROM dormitory_rating dr WHERE dr.dormitory_id=r.dormitory_id AND dr.rating_month=r.rating_month) AS rating_score";
                if(manage(u))out.put("requests",rows(c,rq+",(SELECT ROUND(AVG(g.score),2) FROM grade_info g JOIN student_info s ON s.student_id=g.student_id WHERE s.dormitory_id=r.dormitory_id) AS resident_average FROM dormitory_request r ORDER BY request_id DESC"));
                else if(student(u))out.put("requests",rows(c,rq+" FROM dormitory_request r WHERE r.student_id=? OR r.other_student_id=? ORDER BY request_id DESC",u.ownerId(),u.ownerId()));
            }finally{c.rollback();}
        }return out;
    }
    private static Object roomOf(Connection c,String id)throws SQLException,Rejected{return one(c,"SELECT dormitory_id FROM student_info WHERE student_id=? FOR UPDATE",404,id).get("dormitory_id");}
    private static void refresh(Connection c)throws SQLException{exec(c,"UPDATE dormitory_info d SET resident_count=(SELECT COUNT(*) FROM student_info s WHERE s.dormitory_id=d.dormitory_id)");}
    private static void noActiveSwap(Connection c,String a,String b)throws SQLException,Rejected{require(count(c,"SELECT COUNT(*) FROM dormitory_request WHERE request_type='SWAP' AND request_state IN ('WAITING_CONSENT','PENDING') AND (student_id IN (?,?) OR other_student_id IN (?,?))",a,b,a,b)==0,409,"A participant already has an active exchange request.");}
    public void mutate(AuthenticatedUser u,Map<String,String[]> m)throws SQLException,Rejected{
        require(read(u),403,"Access denied.");String action=p(m,"action");
        try(Connection c=DatabaseConnection.getConnection()){
            c.setAutoCommit(false);
            try{
                // Match the lock order used by student, class and course maintenance.
                rows(c,"SELECT college_id FROM college_info ORDER BY college_id FOR UPDATE");
                switch(action){
                    case "create","update","delete" -> {
                        require(manage(u),403,"Access denied.");String d=id(m,"dormitory_id",5);
                        if(!action.equals("create"))one(c,"SELECT dormitory_id FROM dormitory_info WHERE dormitory_id=? FOR UPDATE",404,d);
                        if(action.equals("delete")){
                            require(count(c,"SELECT COUNT(*) FROM student_info WHERE dormitory_id=?",d)==0,409,"Move residents before deleting the room.");
                            require(count(c,"SELECT COUNT(*) FROM dormitory_rating WHERE dormitory_id=?",d)==0&&count(c,"SELECT COUNT(*) FROM dormitory_request WHERE dormitory_id=? OR other_dormitory_id=?",d,d)==0,409,"Room history prevents deletion.");exec(c,"DELETE FROM dormitory_info WHERE dormitory_id=?",d);
                        }else{
                            String b=text(p(m,"building_number"),20,true),r=text(p(m,"room_number"),20,true),address=text(p(m,"dormitory_address"),200,false),remark=text(p(m,"remark"),200,false);BigDecimal area=decimal(p(m,"dormitory_area"),false);
                            if(action.equals("create"))exec(c,"INSERT INTO dormitory_info(dormitory_id,building_number,room_number,dormitory_area,dormitory_address,remark) VALUES(?,?,?,?,?,?)",d,b,r,area,address,remark);
                            else exec(c,"UPDATE dormitory_info SET building_number=?,room_number=?,dormitory_area=?,dormitory_address=?,remark=? WHERE dormitory_id=?",b,r,area,address,remark,d);
                        }
                    }
                    case "assign" -> {
                        require(assign(u),403,"Access denied.");String sid=id(m,"student_id",16),d=p(m,"dormitory_id");roomOf(c,sid);
                        require(d.isEmpty()||validId(d,5),400,"Invalid room identifier.");if(!d.isEmpty())one(c,"SELECT dormitory_id FROM dormitory_info WHERE dormitory_id=? FOR UPDATE",400,d);
                        exec(c,"UPDATE student_info SET dormitory_id=? WHERE student_id=?",d.isEmpty()?null:d,sid);refresh(c);
                    }
                    case "rate" -> {
                        require(manage(u),403,"Access denied.");String d=id(m,"dormitory_id",5);one(c,"SELECT dormitory_id FROM dormitory_info WHERE dormitory_id=? FOR UPDATE",404,d);BigDecimal score=decimal(p(m,"score"),true);String remark=text(p(m,"remark"),200,true);
                        require(count(c,"SELECT COUNT(*) FROM dormitory_request WHERE dormitory_id=? AND rating_month="+MONTH+" AND request_state IN ('PENDING','APPROVED','REJECTED')",d)==0,409,"Rating is locked after an application.");
                        exec(c,"INSERT INTO dormitory_rating(dormitory_id,rating_month,score,remark) VALUES(?,"+MONTH+",?,?) ON DUPLICATE KEY UPDATE score=?,remark=?",d,score,remark,score,remark);
                    }
                    case "excellence" -> {
                        require(student(u),403,"Access denied.");Object d=roomOf(c,u.ownerId());require(d!=null,409,"No current room assignment.");
                        var r=one(c,"SELECT score FROM dormitory_rating WHERE dormitory_id=? AND rating_month="+MONTH,409,d);require(eligible((BigDecimal)r.get("score")),409,"A good monthly rating is required.");
                        exec(c,"INSERT INTO dormitory_request(request_type,request_state,student_id,dormitory_id,rating_month,reason) VALUES('EXCELLENCE','PENDING',?,?,"+MONTH+",?)",u.ownerId(),d,text(p(m,"reason"),200,true));
                    }
                    case "swap" -> {
                        require(student(u),403,"Access denied.");String other=id(m,"other_student_id",16);require(!u.ownerId().equalsIgnoreCase(other),400,"Select a different student.");var invited=one(c,"SELECT student_id,dormitory_id FROM student_info WHERE student_id=? FOR UPDATE",404,other);other=(String)invited.get("student_id");Object a=roomOf(c,u.ownerId()),b=invited.get("dormitory_id");require(a!=null&&b!=null&&!a.equals(b),409,"Participants must occupy different rooms.");noActiveSwap(c,u.ownerId(),other);
                        exec(c,"INSERT INTO dormitory_request(request_type,request_state,student_id,dormitory_id,other_student_id,other_dormitory_id,reason) VALUES('SWAP','WAITING_CONSENT',?,?,?,?,?)",u.ownerId(),a,other,b,text(p(m,"reason"),200,true));
                    }
                    case "consent","decline","approve","reject" -> {
                        String raw=p(m,"request_id");require(raw.matches("[1-9][0-9]{0,17}"),400,"Invalid request identifier.");long rid=Long.parseLong(raw);
                        boolean consentAction=action.equals("consent")||action.equals("decline");require(consentAction?student(u):manage(u),403,"Access denied.");
                        var r=one(c,"SELECT * FROM dormitory_request WHERE request_id=? FOR UPDATE",404,rid);boolean swap="SWAP".equals(r.get("request_type"));String state=(String)r.get("request_state");
                        if(consentAction){require(swap&&u.ownerId().equals(r.get("other_student_id")),404,"Request not available.");require(state.equals("WAITING_CONSENT"),409,"Request already processed.");
                            if(action.equals("consent")){require(Objects.equals(roomOf(c,(String)r.get("student_id")),r.get("dormitory_id"))&&Objects.equals(roomOf(c,u.ownerId()),r.get("other_dormitory_id")),409,"Assignments changed.");exec(c,"UPDATE dormitory_request SET request_state='PENDING',consent_at=CURRENT_TIMESTAMP WHERE request_id=?",rid);}
                            else exec(c,"UPDATE dormitory_request SET request_state='REJECTED',decision='Exchange declined by invited student.',decided_at=CURRENT_TIMESTAMP WHERE request_id=?",rid);
                        }else{
                            boolean approval=action.equals("approve");require(state.equals("PENDING")||(!approval&&state.equals("WAITING_CONSENT")),409,"Request is not ready for this decision.");String decision=text(p(m,"decision"),200,true);
                            if(approval){String sid=(String)r.get("student_id");require(Objects.equals(roomOf(c,sid),r.get("dormitory_id")),409,"Applicant assignment changed.");
                                if(swap){require(assign(u),403,"Student management permission is required.");String other=(String)r.get("other_student_id");require(r.get("consent_at")!=null&&Objects.equals(roomOf(c,other),r.get("other_dormitory_id")),409,"Consent or assignment is no longer valid.");exec(c,"UPDATE student_info SET dormitory_id=CASE WHEN student_id=? THEN ? ELSE ? END WHERE student_id IN (?,?)",sid,r.get("other_dormitory_id"),r.get("dormitory_id"),sid,other);refresh(c);}
                                else require(eligible((BigDecimal)one(c,"SELECT score FROM dormitory_rating WHERE dormitory_id=? AND rating_month=?",409,r.get("dormitory_id"),r.get("rating_month")).get("score")),409,"Rating no longer eligible.");
                            }
                            exec(c,"UPDATE dormitory_request SET request_state=?,decision=?,decided_at=CURRENT_TIMESTAMP,decided_by=? WHERE request_id=?",approval?"APPROVED":"REJECTED",decision,u.accountId(),rid);
                        }
                    }
                    default -> throw new Rejected(400,"Invalid action.");
                }c.commit();
            }finally{c.rollback();}
        }
    }
}
