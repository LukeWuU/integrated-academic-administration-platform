package com.sims.service;

import com.sims.model.AuthenticatedUser;
import com.sims.util.DatabaseConnection;
import java.math.*;
import java.sql.*;
import java.time.LocalDate;
import java.util.*;

/** Maintains assessment catalogs and calculates separate academic-period results. */
public final class MoralService {
    public static final int PAGE_SIZE=6, BATCH_LIMIT=50;
    public static final class Rejected extends Exception {
        public final int status;
        public Rejected(int status,String message){super(message);this.status=status;}
    }
    private static void require(boolean ok,int status,String message)throws Rejected{if(!ok)throw new Rejected(status,message);}
    private static boolean has(AuthenticatedUser u,String role,String permission){return u!=null&&role.equals(u.accountType())&&u.hasPermission(permission);}
    public static boolean manage(AuthenticatedUser u){return has(u,"ADMINISTRATOR","moral.manage");}
    public static boolean teacher(AuthenticatedUser u){return has(u,"TEACHER","moral.read.college");}
    public static boolean write(AuthenticatedUser u){return teacher(u)&&u.hasPermission("moral.write.college");}
    public static boolean own(AuthenticatedUser u){return has(u,"STUDENT","moral.read.self");}
    public static boolean read(AuthenticatedUser u){return manage(u)||teacher(u)||own(u);}
    public static BigDecimal points(String value,boolean positive)throws Rejected{
        require(value!=null&&value.matches("[0-9]{1,3}(\\.[0-9]{1,2})?"),400,"Invalid score format.");
        BigDecimal n=new BigDecimal(value).setScale(2);require(n.compareTo(new BigDecimal("100"))<=0&&(!positive||n.signum()>0),400,"Score outside permitted range.");return n;
    }
    public static BigDecimal normalize(BigDecimal score,BigDecimal max){return score.multiply(BigDecimal.valueOf(100)).divide(max,2,RoundingMode.HALF_UP);}
    public static BigDecimal mean(List<BigDecimal> values,int expected){if(expected<=0||values.size()!=expected||values.stream().anyMatch(Objects::isNull))return null;return values.stream().reduce(BigDecimal.ZERO,BigDecimal::add).divide(BigDecimal.valueOf(expected),2,RoundingMode.HALF_UP);}
    public static List<String> batch(String raw)throws Rejected{require(raw!=null&&raw.length()<=1000,400,"Invalid student list.");String[] ids=raw.strip().split("[\\s,]+",-1);require(ids.length<=BATCH_LIMIT,400,"Select up to 50 students.");Set<String> result=new TreeSet<>();for(String id:ids){require(id.matches("[A-Za-z0-9_-]{1,16}")&&result.add(id.toUpperCase(Locale.ROOT)),400,"Invalid or duplicate student ID.");}return List.copyOf(result);}
    private static String p(Map<String,String[]> m,String k){String[] a=m.get(k);return a==null||a.length==0||a[0]==null?"":a[0].strip();}
    private static String text(String s,int max,boolean required)throws Rejected{require(s.length()<=max&&(!required||!s.isBlank()),400,"Invalid text field.");return s;}
    private static String id(String s,int max)throws Rejected{require(s.matches("[A-Za-z0-9_-]{1,"+max+"}"),400,"Invalid identifier.");return s;}
    private static int number(String s,int max)throws Rejected{require(s.matches("[1-"+max+"]"),400,"Invalid academic period.");return Integer.parseInt(s);}
    private static int page(String s){try{return Math.max(1,Math.min(100000,Integer.parseInt(s)));}catch(NumberFormatException e){return 1;}}
    private static void bind(PreparedStatement s,Object... args)throws SQLException{for(int i=0;i<args.length;i++)s.setObject(i+1,args[i]);}
    private static List<Map<String,Object>> rows(Connection c,String sql,Object... args)throws SQLException{
        try(PreparedStatement s=c.prepareStatement(sql)){bind(s,args);try(ResultSet r=s.executeQuery()){List<Map<String,Object>> list=new ArrayList<>();while(r.next()){Map<String,Object> row=new LinkedHashMap<>();for(int i=1;i<=r.getMetaData().getColumnCount();i++)row.put(r.getMetaData().getColumnLabel(i),r.getObject(i));list.add(row);}return list;}}
    }
    private static Map<String,Object> one(Connection c,String sql,Object... args)throws SQLException,Rejected{var list=rows(c,sql,args);require(list.size()==1,404,"Record not available.");return list.get(0);}
    private static int exec(Connection c,String sql,Object... args)throws SQLException{try(PreparedStatement s=c.prepareStatement(sql)){bind(s,args);return s.executeUpdate();}}
    private static long count(Connection c,String sql,Object... args)throws SQLException{try(PreparedStatement s=c.prepareStatement(sql)){bind(s,args);try(ResultSet r=s.executeQuery()){r.next();return r.getLong(1);}}}
    private static BigDecimal dec(Object o){return new BigDecimal(o.toString());}
    private static String scope(AuthenticatedUser u,List<Object> args){if(manage(u))return "1=1";args.add(u.ownerId());return teacher(u)?"s.college_id=(SELECT t.college_id FROM teacher_info t WHERE t.teacher_id=?)":"s.student_id=?";}
    private static final String CATALOG="SELECT m.*, (SELECT COUNT(*) FROM student_moral_record r JOIN moral_indicator_info i ON i.moral_indicator_id=r.moral_indicator_id WHERE i.moral_id=m.moral_id) AS record_count FROM moral_info m";
    private static final String INDICATORS="SELECT * FROM moral_indicator_info WHERE moral_id=? ORDER BY moral_indicator_id";
    private static BigDecimal maximum(List<Map<String,Object>> indicators){return indicators.stream().map(i->dec(i.get("max_score"))).reduce(BigDecimal.ZERO,BigDecimal::add);}
    public static LocalDate periodStart(LocalDate enrollment,int year,int semester){int base=enrollment.getYear()-(enrollment.getMonthValue()<9?1:0)+year-1;return semester==1?LocalDate.of(base,9,1):LocalDate.of(base+1,2,1);}
    private static LocalDate periodEnd(LocalDate start,int semester){return start.plusMonths(semester==1?5:7);}
    private static Set<String> assigned(Connection c,Map<String,Object> student,int year,int semester)throws SQLException{
        Object enrollment=student.get("enrollment_date");if(enrollment==null)return new TreeSet<>();LocalDate start=periodStart(LocalDate.parse(enrollment.toString()),year,semester);
        Set<String> teachers=new TreeSet<>();for(var r:rows(c,"SELECT DISTINCT l.teacher_id FROM lesson_info l JOIN teacher_info t ON t.teacher_id=l.teacher_id WHERE l.class_id=? AND t.college_id=? AND l.class_time>=? AND l.class_time<?",student.get("class_id"),student.get("college_id"),start,periodEnd(start,semester)))teachers.add(r.get("teacher_id").toString());return teachers;
    }
    private static final String SCORES="SELECT r.*,i.moral_name,i.max_score,t.teacher_name FROM student_moral_record r JOIN moral_indicator_info i ON i.moral_indicator_id=r.moral_indicator_id JOIN teacher_info t ON t.teacher_id=r.teacher_id WHERE r.student_id=? AND i.moral_id=? ORDER BY r.study_year,r.semester,r.teacher_id,r.moral_indicator_id";
    private static Map<String,Object> statistics(Connection c,Map<String,Object> student,Map<String,Object> category,List<Map<String,Object>> indicators,List<Map<String,Object>> records)throws SQLException{
        List<Map<String,Object>> semesters=new ArrayList<>(),years=new ArrayList<>();List<BigDecimal> yearly=new ArrayList<>();BigDecimal max=dec(category.get("moral_sum"));boolean valid=!indicators.isEmpty()&&maximum(indicators).compareTo(max)==0;
        for(int y=1;y<=4;y++){List<BigDecimal> termValues=new ArrayList<>();for(int term=1;term<=2;term++){
            Set<String> expected=assigned(c,student,y,term);Map<String,List<BigDecimal>> actual=new TreeMap<>();
            for(var r:records)if(((Number)r.get("study_year")).intValue()==y&&((Number)r.get("semester")).intValue()==term){String t=r.get("teacher_id").toString();expected.add(t);BigDecimal v=dec(r.get("score"));actual.computeIfAbsent(t,k->new ArrayList<>()).add(v.signum()>=0&&v.compareTo(dec(r.get("max_score")))<=0?v:null);}
            List<BigDecimal> totals=new ArrayList<>();for(var scores:actual.values())if(valid&&scores.size()==indicators.size()&&scores.stream().noneMatch(Objects::isNull))totals.add(normalize(scores.stream().reduce(BigDecimal.ZERO,BigDecimal::add),max));
            BigDecimal score=mean(totals,expected.size());Map<String,Object> row=new LinkedHashMap<>();row.put("year",y);row.put("semester",term);row.put("expected",expected.size());row.put("completed",totals.size());row.put("score",score);semesters.add(row);termValues.add(score);
        }BigDecimal annual=mean(termValues,2);Map<String,Object> row=new LinkedHashMap<>();row.put("year",y);row.put("score",annual);years.add(row);yearly.add(annual);}
        Map<String,Object> out=new HashMap<>();out.put("semesters",semesters);out.put("years",years);out.put("finalScore",mean(yearly,4));return out;
    }
    public Map<String,Object> view(AuthenticatedUser u,Map<String,String[]> m)throws SQLException,Rejected{
        require(read(u),403,"Moral assessment access denied.");String category=p(m,"category");if(category.isEmpty())category="M0002";id(category,12);
        String selected=p(m,"id"),q=text(p(m,"q"),100,false),classId=text(p(m,"class_id"),6,false);if(!selected.isEmpty())id(selected,16);
        int year=p(m,"year").isEmpty()?1:number(p(m,"year"),4),semester=p(m,"semester").isEmpty()?1:number(p(m,"semester"),2);
        Map<String,Object> out=new HashMap<>();out.put("canManage",manage(u));out.put("canWrite",write(u));out.put("q",q);out.put("classFilter",classId);out.put("year",year);out.put("semester",semester);out.put("categoryId",category);
        try(Connection c=DatabaseConnection.getConnection()){
            c.setReadOnly(true);c.setAutoCommit(false);try{
                out.put("categories",rows(c,CATALOG+" ORDER BY moral_id"));var cat=one(c,CATALOG+" WHERE m.moral_id=?",category);var indicators=rows(c,INDICATORS,category);out.put("category",cat);out.put("indicators",indicators);out.put("maximumTotal",maximum(indicators));
                List<Object> args=new ArrayList<>();String w=" WHERE "+scope(u,args);if(!q.isEmpty()){w+=" AND (LOCATE(?,s.student_id)>0 OR LOCATE(?,s.student_name)>0)";args.add(q);args.add(q);}if(!classId.isEmpty()){w+=" AND s.class_id=?";args.add(classId);}
                long total=count(c,"SELECT COUNT(*) FROM student_info s"+w,args.toArray());long pages=Math.max(1,(total+PAGE_SIZE-1)/PAGE_SIZE),current=Math.min(page(p(m,"page")),pages);out.put("total",total);out.put("pages",pages);out.put("pageNumber",current);args.add(PAGE_SIZE);args.add((current-1)*PAGE_SIZE);
                var students=rows(c,"SELECT s.student_id,s.student_name,s.class_id,s.college_id,s.enrollment_date FROM student_info s"+w+" ORDER BY s.student_id LIMIT ? OFFSET ?",args.toArray());out.put("students",students);
                for(var s:students){var records=rows(c,SCORES,s.get("student_id"),category);var stats=statistics(c,s,cat,indicators,records);@SuppressWarnings("unchecked") var terms=(List<Map<String,Object>>)stats.get("semesters");s.put("term_score",terms.get((year-1)*2+semester-1).get("score"));}
                if(!selected.isEmpty()){args=new ArrayList<>();String allowed=scope(u,args);args.add(selected);var s=one(c,"SELECT s.student_id,s.student_name,s.class_id,s.college_id,s.enrollment_date FROM student_info s WHERE "+allowed+" AND s.student_id=?",args.toArray());out.put("selected",s);var records=rows(c,SCORES,selected,category);out.putAll(statistics(c,s,cat,indicators,records));out.put("scores",records.stream().filter(r->((Number)r.get("study_year")).intValue()==year&&((Number)r.get("semester")).intValue()==semester).toList());out.put("canScoreSelected",write(u)&&assigned(c,s,year,semester).contains(u.ownerId()));}
                c.commit();return out;
            }catch(SQLException|Rejected|RuntimeException e){c.rollback();throw e;}
        }
    }
    /** Scholarship reviewers and applicants receive completed comprehensive semesters only. */
    public static List<Map<String,Object>> scholarshipReference(Connection c,AuthenticatedUser u,String student)throws SQLException{
        if(!manage(u)&&!(own(u)&&u.ownerId().equals(student)))return List.of();
        var cats=rows(c,CATALOG+" WHERE m.moral_id='M0002'");var people=rows(c,"SELECT student_id,class_id,college_id,enrollment_date FROM student_info WHERE student_id=?",student);if(cats.isEmpty()||people.isEmpty())return List.of();
        var stats=statistics(c,people.get(0),cats.get(0),rows(c,INDICATORS,"M0002"),rows(c,SCORES,student,"M0002"));
        @SuppressWarnings("unchecked") var terms=(List<Map<String,Object>>)stats.get("semesters");return terms.stream().filter(r->r.get("score")!=null).toList();
    }
    private static Map<String,Object> lockCategory(Connection c,String id)throws SQLException,Rejected{return one(c,"SELECT * FROM moral_info WHERE moral_id=? FOR UPDATE",id);}
    private static void unlocked(Connection c,String category)throws SQLException,Rejected{require(count(c,"SELECT COUNT(*) FROM student_moral_record r JOIN moral_indicator_info i ON i.moral_indicator_id=r.moral_indicator_id WHERE i.moral_id=?",category)==0,409,"A scored catalog cannot be changed. Create a new category for a revised assessment.");}
    public void mutate(AuthenticatedUser u,Map<String,String[]> m)throws SQLException,Rejected{
        String action=p(m,"action");boolean scoring=action.equals("score")||action.equals("batchScore");require(scoring?write(u):manage(u),403,"Operation not permitted.");String category=id(p(m,"category"),12);
        try(Connection c=DatabaseConnection.getConnection()){c.setTransactionIsolation(Connection.TRANSACTION_READ_COMMITTED);c.setAutoCommit(false);try{
            if(action.equals("createCategory")){exec(c,"INSERT INTO moral_info(moral_id,moral_type,moral_sum,remark) VALUES(?,?,?,?)",category,text(p(m,"name"),100,true),points(p(m,"maximum"),true),text(p(m,"remark"),200,false));}
            else {var cat=lockCategory(c,category);var indicators=rows(c,INDICATORS,category);
                if(scoring){String indicator=id(p(m,"indicator"),16);var item=one(c,"SELECT * FROM moral_indicator_info WHERE moral_id=? AND moral_indicator_id=? FOR UPDATE",category,indicator);BigDecimal score=points(p(m,"score"),false);require(score.compareTo(dec(item.get("max_score")))<=0,400,"Score exceeds indicator maximum.");require(maximum(indicators).compareTo(dec(cat.get("moral_sum")))==0,409,"Catalog points must equal category maximum before scoring.");int year=number(p(m,"year"),4),term=number(p(m,"semester"),2);String remark=text(p(m,"remark"),200,false);List<String> ids=action.equals("score")?List.of(id(p(m,"student_id"),16)):batch(p(m,"student_ids"));
                    for(String student:ids){var s=one(c,"SELECT student_id,class_id,college_id,enrollment_date FROM student_info WHERE student_id=? FOR UPDATE",student);require(assigned(c,s,year,term).contains(u.ownerId()),404,"Student not available for this teaching period.");exec(c,"INSERT INTO student_moral_record(student_id,moral_indicator_id,teacher_id,study_year,semester,score,score_date,remark) VALUES(?,?,?,?,?,?,CURRENT_DATE,?) ON DUPLICATE KEY UPDATE score=?,score_date=CURRENT_DATE,remark=?",student,indicator,u.ownerId(),year,term,score,remark,score,remark);}
                } else {unlocked(c,category);switch(action){
                    case "updateCategory" -> {BigDecimal max=points(p(m,"maximum"),true);require(maximum(indicators).compareTo(max)<=0,400,"Maximum cannot be below the indicator total.");exec(c,"UPDATE moral_info SET moral_type=?,moral_sum=?,remark=? WHERE moral_id=?",text(p(m,"name"),100,true),max,text(p(m,"remark"),200,false),category);}
                    case "deleteCategory" -> {require(!Set.of("M0001","M0002").contains(category.toUpperCase(Locale.ROOT)),409,"Default categories cannot be deleted.");require(indicators.isEmpty(),409,"Remove unused indicators first.");exec(c,"DELETE FROM moral_info WHERE moral_id=?",category);}
                    case "createIndicator", "updateIndicator" -> {String indicator=id(p(m,"indicator"),16);BigDecimal max=points(p(m,"maximum"),true),sum=maximum(indicators);String name=text(p(m,"name"),100,true),type=text(p(m,"type"),100,true),remark=text(p(m,"remark"),200,false);if(action.equals("updateIndicator")){var old=one(c,"SELECT * FROM moral_indicator_info WHERE moral_id=? AND moral_indicator_id=?",category,indicator);sum=sum.subtract(dec(old.get("max_score")));}require(sum.add(max).compareTo(dec(cat.get("moral_sum")))<=0,400,"Indicator total exceeds category maximum.");if(action.equals("createIndicator"))exec(c,"INSERT INTO moral_indicator_info(moral_indicator_id,moral_id,moral_name,moral_type,max_score,remark) VALUES(?,?,?,?,?,?)",indicator,category,name,type,max,remark);else exec(c,"UPDATE moral_indicator_info SET moral_name=?,moral_type=?,max_score=?,remark=? WHERE moral_id=? AND moral_indicator_id=?",name,type,max,remark,category,indicator);}
                    case "deleteIndicator" -> {require(exec(c,"DELETE FROM moral_indicator_info WHERE moral_id=? AND moral_indicator_id=?",category,id(p(m,"indicator"),16))==1,404,"Indicator not available.");}
                    default -> throw new Rejected(400,"Unknown operation.");
                }}
            }c.commit();
        }catch(SQLException|Rejected|RuntimeException e){c.rollback();throw e;}}
    }
}
