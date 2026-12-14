package com.sims.service;
import com.sims.model.AuthenticatedUser;
import java.util.Set;

/** Checks role and input validation rules without database credentials. */
public final class StudentPolicyCheck {
    private static int total,passed;
    private static void check(String name,boolean ok){total++;if(ok)passed++;System.out.println((ok?"[PASS] ":"[FAIL] ")+name);}
    private static AuthenticatedUser user(String type,String... permissions){return new AuthenticatedUser(1,"test",type,type,"S001","Test",Set.of(permissions));}
    private static boolean rejects(StudentService.Field f,String s){try{StudentService.value(f,s);return false;}catch(StudentService.Rejected e){return e.status()==400;}}
    public static void main(String[] args) throws Exception {
        check("Administrator management",StudentService.canManage(user("ADMINISTRATOR","student.manage")));
        check("Administrator without permission denied",!StudentService.canRead(user("ADMINISTRATOR")));
        check("Teacher assigned read",StudentService.canRead(user("TEACHER","student.read.assigned")));
        check("Teacher write denied",!StudentService.canManage(user("TEACHER","student.manage")));
        check("Student own read",StudentService.canRead(user("STUDENT","student.read.self")));
        check("Student write denied",!StudentService.canManage(user("STUDENT","student.manage")));
        check("Anonymous denied",!StudentService.canRead(null));
        check("Cross-type permission denied",!StudentService.canRead(user("STUDENT","student.read.assigned")));
        check("Valid student ID",StudentService.validId("S20240001"));
        check("Invalid student ID",!StudentService.validId("S' OR 1=1"));
        check("Oversized student ID",!StudentService.validId("A".repeat(17)));
        check("Page lower bound",StudentService.pageNumber("-1")==1);
        check("Invalid page default",StudentService.pageNumber("x")==1);
        check("Page upper bound",StudentService.pageNumber("999999")==100000);
        var name=new StudentService.Field("student_name","Student name","text",20,true);
        var age=new StudentService.Field("age","Age","number",3,false);
        var date=new StudentService.Field("birthday","Birthday","date",10,false);
        check("Required name",rejects(name," "));
        check("Length validation",rejects(name,"A".repeat(21)));
        check("Age range",rejects(age,"151")&&rejects(age,"-1"));
        check("Date validation",rejects(date,"2025-02-30"));
        check("Valid date",StudentService.value(date,"2024-02-29").toString().equals("2024-02-29"));
        check("Optional blank value",StudentService.value(age,"")==null);
        System.out.printf("Total Tests: %d%nPassed: %d%nFailed: %d%n",total,passed,total-passed);
        System.out.println("OVERALL RESULT: "+(total==20&&passed==20?"PASS":"FAIL"));
        if(total!=20||passed!=20)System.exit(1);
    }
}
