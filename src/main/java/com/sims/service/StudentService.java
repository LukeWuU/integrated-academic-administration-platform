package com.sims.service;

import com.sims.model.AuthenticatedUser;
import com.sims.util.DatabaseConnection;
import java.sql.*;
import java.time.LocalDate;
import java.util.*;

/** Student profile queries and transactional maintenance. */
public final class StudentService {
    public static final int PAGE_SIZE = 6;
    public static final class Rejected extends Exception {
        private final int status;
        public Rejected(int status, String message) { super(message); this.status = status; }
        public int status() { return status; }
    }
    public record Field(String name, String label, String inputType, int length, boolean required) {
        public String getName() { return name; }
        public String getLabel() { return label; }
        public String getInputType() { return inputType; }
        public int getLength() { return length; }
        public boolean isRequired() { return required; }
    }
    private static final Map<String,String> OPTIONAL;
    static {
        Map<String,String> f = new LinkedHashMap<>();
        for (String[] pair : new String[][] {
            {"age","Age"},{"student_age","Age"},{"gender","Gender"},{"sex","Gender"},{"student_gender","Gender"},
            {"ethnicity","Ethnicity"},{"nationality","Nationality"},{"nation","Ethnicity"},
            {"political_status","Political status"},{"political_landscape","Political status"},{"political_affiliation","Political status"},
            {"card_id","Identity number"},{"identity_card","Identity number"},{"identity_number","Identity number"},
            {"id_card","Identity number"},{"id_card_number","Identity number"},{"identity_card_number","Identity number"},
            {"id_number","Identity number"},{"id_card_no","Identity number"},{"identity_card_no","Identity number"},
            {"telephone","Telephone"},{"phone","Telephone"},{"phone_number","Telephone"},
            {"contact_number","Telephone"},{"contact_phone","Telephone"},{"mobile","Telephone"},{"birthday","Date of birth"},{"birth_date","Date of birth"},
            {"date_of_birth","Date of birth"},{"birthplace","Place of origin"},{"birth_place","Place of origin"},
            {"source","Place of origin"},{"student_source","Place of origin"},{"native_place","Place of origin"},{"origin","Place of origin"},{"hometown","Place of origin"},
            {"enrollment_date","Enrollment date"},{"address","Home address"},{"home_address","Home address"},
            {"remark","Remarks"}}) f.put(pair[0],pair[1]);
        OPTIONAL = Collections.unmodifiableMap(f);
    }
    public static boolean canManage(AuthenticatedUser u) {
        return u != null && "ADMINISTRATOR".equals(u.accountType()) && u.hasPermission("student.manage");
    }
    public static boolean canRead(AuthenticatedUser u) {
        return canManage(u) || u != null && (("TEACHER".equals(u.accountType()) && u.hasPermission("student.read.assigned"))
                || ("STUDENT".equals(u.accountType()) && u.hasPermission("student.read.self")));
    }
    public static boolean validId(String s) { return s != null && s.matches("[A-Za-z0-9_-]{1,16}"); }
    public static int pageNumber(String s) {
        try { return Math.max(1,Math.min(100000,Integer.parseInt(s))); }
        catch (NumberFormatException ex) { return 1; }
    }
    private static void require(boolean b, int status, String message) throws Rejected {
        if (!b) throw new Rejected(status,message);
    }
    private static List<Map<String,Object>> rows(Connection c,String sql,Object... args) throws SQLException {
        try (PreparedStatement p=c.prepareStatement(sql)) {
            bind(p,args);
            try (ResultSet r=p.executeQuery()) {
                List<Map<String,Object>> result=new ArrayList<>();
                while(r.next()) {
                    Map<String,Object> row=new LinkedHashMap<>();
                    for(int i=1;i<=r.getMetaData().getColumnCount();i++) row.put(r.getMetaData().getColumnLabel(i),r.getObject(i));
                    result.add(row);
                }
                return result;
            }
        }
    }
    private static void bind(PreparedStatement p,Object... args) throws SQLException {
        for(int i=0;i<args.length;i++) p.setObject(i+1,args[i]);
    }
    private static int execute(Connection c,String sql,Object... args) throws SQLException {
        try(PreparedStatement p=c.prepareStatement(sql)) { bind(p,args); return p.executeUpdate(); }
    }
    private static long count(Connection c,String sql,Object... args) throws SQLException {
        try(PreparedStatement p=c.prepareStatement(sql)) { bind(p,args); try(ResultSet r=p.executeQuery()) { r.next(); return r.getLong(1); } }
    }
    private static List<Field> fields(Connection c) throws SQLException {
        Map<String,Field> available=new HashMap<>();
        try(PreparedStatement p=c.prepareStatement("SELECT * FROM student_info WHERE 1=0"); ResultSet r=p.executeQuery()) {
            ResultSetMetaData m=r.getMetaData();
            for(int i=1;i<=m.getColumnCount();i++) {
                String name=m.getColumnName(i).toLowerCase(Locale.ROOT);
                if (!OPTIONAL.containsKey(name) && !"student_name".equals(name)) continue;
                String type=switch(m.getColumnType(i)) {
                    case Types.DATE, Types.TIMESTAMP -> "date";
                    case Types.INTEGER, Types.SMALLINT, Types.TINYINT, Types.BIGINT -> "number";
                    default -> "text";
                };
                available.put(name,new Field(name, "student_name".equals(name)?"Student name":OPTIONAL.get(name),type,
                    Math.min(2000,Math.max(1,m.getPrecision(i))),"student_name".equals(name)||m.isNullable(i)==ResultSetMetaData.columnNoNulls));
            }
        }
        List<Field> result=new ArrayList<>();
        if(!available.containsKey("student_name")) throw new SQLException("Student name column is unavailable.");
        result.add(available.get("student_name"));
        for(String name:OPTIONAL.keySet()) if(available.containsKey(name)) result.add(available.get(name));
        return result;
    }
    private static String text(String s) { return s==null?"":s.strip(); }
    public static Object value(Field f,String raw) throws Rejected {
        String s=text(raw);
        if(s.isEmpty()) { require(!f.required(),400,f.label()+" is required."); return null; }
        if("date".equals(f.inputType())) {
            try { return java.sql.Date.valueOf(LocalDate.parse(s)); }
            catch(IllegalArgumentException | java.time.DateTimeException e) { throw new Rejected(400,"Invalid "+f.label()+"."); }
        }
        if("number".equals(f.inputType())) {
            try { int n=Integer.parseInt(s); require(n>=0 && (!Set.of("age","student_age").contains(f.name()) || n<=150),400,"Invalid "+f.label()+"."); return n; }
            catch(NumberFormatException e) { throw new Rejected(400,"Invalid "+f.label()+"."); }
        }
        require(s.length()<=f.length(),400,f.label()+" is too long.");
        return s;
    }
    private static final String JOIN=" FROM student_info s JOIN college_info co ON co.college_id=s.college_id JOIN major_info m ON m.major_id=s.major_id JOIN class_info cl ON cl.class_id=s.class_id LEFT JOIN dormitory_info d ON d.dormitory_id=s.dormitory_id ";
    private static String scope(AuthenticatedUser u,List<Object> args) {
        if(canManage(u)) return "1=1";
        args.add(u.ownerId());
        return "STUDENT".equals(u.accountType()) ? "s.student_id=?" : "EXISTS (SELECT 1 FROM lesson_info l WHERE l.class_id=s.class_id AND l.teacher_id=?)";
    }
    private static String literalLike(String s) { return "%"+s.replace("!","!!").replace("%","!%").replace("_","!_")+"%"; }
    public Map<String,Object> page(AuthenticatedUser u,Map<String,String[]> params) throws SQLException,Rejected {
        require(canRead(u),403,"Access denied.");
        try(Connection c=DatabaseConnection.getConnection()) {
            c.setReadOnly(true); c.setAutoCommit(false);
            try {
                Map<String,Object> result=new HashMap<>();
                boolean manage=canManage(u), personal="STUDENT".equals(u.accountType());
                List<Field> fields=fields(c);
                // Teachers receive only academic identification and organization fields.
                List<Field> detailFields=manage||personal?fields:fields.stream().filter(f->f.name().equals("student_name")).toList();
                String columns="s.student_id,s.student_name,s.college_id,s.major_id,s.class_id,s.dormitory_id,co.college_name,m.major_name,cl.class_name";
                List<Field> listFields=detailFields.stream().filter(f->Set.of("Gender","Ethnicity","Political status").contains(f.label())).toList();
                String listExtra=listFields.stream().map(f->",s."+f.name()).reduce("",String::concat);
                result.put("listFields",listFields);
                result.put("listFieldCount",listFields.size());
                String extra=detailFields.stream().filter(f->!f.name().equals("student_name")).map(f->",s."+f.name()).reduce("",String::concat);
                List<Object> args=new ArrayList<>();
                String where=" WHERE "+scope(u,args);
                String id=text(param(params,"id")), q=text(param(params,"q"));
                require(q.length()<=100,400,"Search text is too long.");
                if(!q.isEmpty()) { where+=" AND (s.student_id LIKE ? ESCAPE '!' OR s.student_name LIKE ? ESCAPE '!')"; args.add(literalLike(q));args.add(literalLike(q)); }
                for(String key:List.of("college_id","major_id","class_id","dormitory_id")) {
                    String filter=text(param(params,key));
                    require(filter.length()<=32,400,"Invalid organization filter.");
                    if(!filter.isEmpty()) { where+=" AND s."+key+"=?";args.add(filter); }
                    result.put(key+"Filter",filter);
                }
                long total=count(c,"SELECT COUNT(*)"+JOIN+where,args.toArray());
                int pages=(int)Math.max(1,(total+PAGE_SIZE-1)/PAGE_SIZE);
                int page=Math.min(pages,pageNumber(param(params,"page")));
                List<Object> paged=new ArrayList<>(args);paged.add(PAGE_SIZE);paged.add((page-1L)*PAGE_SIZE);
                result.put("students",rows(c,"SELECT "+columns+listExtra+JOIN+where+" ORDER BY s.student_id LIMIT ? OFFSET ?",paged.toArray()));
                result.put("pageLinks",new ArrayList<>(new LinkedHashSet<>(List.of(1,page-1,page+1,pages))));
                result.put("total",total);result.put("pages",pages);result.put("pageNumber",page);result.put("q",q);
                result.put("canManageStudents",manage); result.put("fields",detailFields);
                if(manage) {
                    result.put("classes",rows(c,"SELECT cl.class_id,cl.class_name,m.major_name,co.college_name FROM class_info cl JOIN major_info m ON cl.major_id=m.major_id JOIN college_info co ON cl.college_id=co.college_id ORDER BY cl.class_id"));
                    result.put("dormitories",rows(c,"SELECT dormitory_id,building_number,room_number FROM dormitory_info ORDER BY dormitory_id"));
                }
                if(!id.isEmpty()) {
                    require(validId(id),400,"Invalid student ID.");
                    List<Object> detailArgs=new ArrayList<>(); String detailScope=scope(u,detailArgs); detailArgs.add(id);
                    List<Map<String,Object>> found=rows(c,"SELECT "+columns+extra+JOIN+" WHERE "+detailScope+" AND BINARY s.student_id=?",detailArgs.toArray());
                    require(!found.isEmpty(),404,"Student record not found.");
                    Map<String,Object> selected=found.get(0);
                    for(Field field:detailFields) {
                        Object fieldValue=selected.get(field.name());
                        if("date".equals(field.inputType()) && fieldValue!=null) {
                            if(fieldValue instanceof java.sql.Date date) selected.put(field.name(),date.toLocalDate().toString());
                            else if(fieldValue instanceof java.sql.Timestamp timestamp) selected.put(field.name(),timestamp.toLocalDateTime().toLocalDate().toString());
                            else if(fieldValue instanceof java.time.LocalDateTime dateTime) selected.put(field.name(),dateTime.toLocalDate().toString());
                        }
                    }
                    result.put("selected",selected);
                }
                c.commit();return result;
            } finally { c.rollback(); }
        }
    }
    private static String param(Map<String,String[]> p,String name) { String[] a=p.get(name); return a==null||a.length==0?null:a[0]; }
    private static void refreshCounts(Connection c) throws SQLException {
        execute(c,"UPDATE college_info co SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.college_id=co.college_id)");
        execute(c,"UPDATE major_info m SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.major_id=m.major_id)");
        execute(c,"UPDATE class_info cl SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.class_id=cl.class_id)");
        execute(c,"UPDATE dormitory_info d SET resident_count=(SELECT COUNT(*) FROM student_info s WHERE s.dormitory_id=d.dormitory_id)");
        execute(c,"UPDATE lesson_info l SET student_count=(SELECT COUNT(*) FROM student_info s WHERE s.class_id=l.class_id)");
    }
    public void write(AuthenticatedUser u,String action,Map<String,String[]> params) throws SQLException,Rejected {
        require(canManage(u),403,"Access denied.");
        require(Set.of("create","update","delete").contains(action==null?"":action),400,"Invalid action.");
        String id=text(param(params,"student_id"));require(validId(id),400,"Invalid student ID.");
        try(Connection c=DatabaseConnection.getConnection()) {
            c.setAutoCommit(false);
            try {
                // Serialize student maintenance and derived count updates.
                rows(c,"SELECT college_id FROM college_info ORDER BY college_id FOR UPDATE");
                List<Map<String,Object>> existing=rows(c,"SELECT student_id,class_id,college_id FROM student_info WHERE BINARY student_id=? FOR UPDATE",id);
                boolean create="create".equals(action);
                require(create?existing.isEmpty():!existing.isEmpty(),create?409:404,create?"Student ID already exists.":"Student record not found.");
                if("delete".equals(action)) {
                    // Never silently remove related business history or login access.
                    for(String table:List.of("user_account","grade_info","status_info","tuition_info","scholarship_info","student_moral_record","course_selection","grade_request","dormitory_request","scholarship_request"))
                        require(count(c,"SELECT COUNT(*) FROM "+table+" WHERE student_id=?",id)==0,409,"Remove or resolve related records before deleting this profile.");
                    require(count(c,"SELECT COUNT(*) FROM dormitory_request WHERE other_student_id=?",id)==0,409,"Dormitory request history references this profile.");
                    require(execute(c,"DELETE FROM student_info WHERE BINARY student_id=?",id)==1,409,"Student was not deleted.");
                } else {
                    String classId=text(param(params,"class_id")), dorm=text(param(params,"dormitory_id"));
                    List<Map<String,Object>> org=rows(c,"SELECT class_id,major_id,college_id FROM class_info WHERE class_id=? FOR UPDATE",classId);
                    require(org.size()==1,400,"Select an existing class.");
                    if(!dorm.isEmpty()) require(count(c,"SELECT COUNT(*) FROM dormitory_info WHERE dormitory_id=?",dorm)==1,400,"Select an existing dormitory.");
                    String college=org.get(0).get("college_id").toString();
                    if(!create) {
                        require(count(c,"SELECT COUNT(*) FROM grade_info g WHERE g.student_id=? AND NOT EXISTS (SELECT 1 FROM lesson_info l WHERE l.course_id=g.course_id AND l.class_id=?)",id,classId)==0,409,"Existing grades do not match the selected class.");
                        require(count(c,"SELECT COUNT(*) FROM course_selection e WHERE e.student_id=? AND NOT EXISTS (SELECT 1 FROM lesson_info l WHERE l.course_id=e.course_id AND l.class_id=?)",id,classId)==0,409,"Existing course selections do not match the selected class.");
                        require(count(c,"SELECT COUNT(*) FROM student_moral_record r JOIN teacher_info t ON t.teacher_id=r.teacher_id WHERE r.student_id=? AND t.college_id<>?",id,college)==0,409,"Existing conduct records do not match the selected college.");
                    }
                    Map<String,Object> values=new LinkedHashMap<>();
                    for(Field f:fields(c)) values.put(f.name(),value(f,param(params,f.name())));
                    values.put("class_id",org.get(0).get("class_id")); values.put("major_id",org.get(0).get("major_id")); values.put("college_id",college); values.put("dormitory_id",dorm.isEmpty()?null:dorm);
                    if(create) {
                        values.put("student_id",id);
                        String marks=String.join(",",Collections.nCopies(values.size(),"?"));
                        execute(c,"INSERT INTO student_info ("+String.join(",",values.keySet())+") VALUES ("+marks+")",values.values().toArray());
                    } else {
                        String set=String.join(",",values.keySet().stream().map(k->k+"=?").toList());
                        List<Object> args=new ArrayList<>(values.values());args.add(id);
                        execute(c,"UPDATE student_info SET "+set+" WHERE BINARY student_id=?",args.toArray());
                    }
                }
                refreshCounts(c);c.commit();
            } finally { c.rollback(); }
        }
    }
}
