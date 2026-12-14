package com.sims.service;
import com.sims.model.AuthenticatedUser;
import java.util.Set;
import java.math.BigDecimal;

public final class CoursePolicyCheck {
    private static int total, passed;
    private static void check(String name,boolean result){total++;if(result)passed++;System.out.println((result?"[PASS] ":"[FAIL] ")+name);}
    private interface Operation {void run()throws Exception;}
    private static boolean rejects(Operation op){try{op.run();return false;}catch(CourseService.Rejected e){return e.status==400;}catch(Exception e){return false;}}
    private static AuthenticatedUser user(String type,String permission){return new AuthenticatedUser(1,"test",type,type,"test","Test",Set.of(permission));}
    public static void main(String[] args)throws Exception{
        check("Administrator management",CourseService.admin(user("ADMINISTRATOR","course.manage")));
        check("Missing administrator permission",!CourseService.read(user("ADMINISTRATOR","grade.manage")));
        check("Teacher assigned read",CourseService.teacher(user("TEACHER","course.read.assigned")));
        check("Teacher management denied",!CourseService.admin(user("TEACHER","course.manage")));
        check("Student own read",CourseService.student(user("STUDENT","course.read.self")));
        check("Student management denied",!CourseService.admin(user("STUDENT","course.manage")));
        check("Anonymous denied",!CourseService.read(null));
        check("Valid course identifier",CourseService.validId("C0000001",8));
        check("Invalid identifier",!CourseService.validId("C 0001",8));
        check("Oversized identifier",!CourseService.validId("C00000001",8));
        check("Required name",rejects(()->CourseService.text(" ",100,true)));
        check("Text length",rejects(()->CourseService.text("A".repeat(101),100,true)));
        check("Positive hours",CourseService.number("32",1,4294967295L)==32);
        check("Zero hours denied",rejects(()->CourseService.number("0",1,4294967295L)));
        check("Zero credits",CourseService.number("0",0,4294967295L)==0);
        check("Unsigned range",rejects(()->CourseService.number("4294967296",0,4294967295L)));
        check("Decimal price",CourseService.price("59.90").equals(new BigDecimal("59.90")));
        check("Negative price denied",rejects(()->CourseService.price("-1")));
        check("Excess price precision denied",rejects(()->CourseService.price("1.001")));
        check("Optional price",CourseService.price("")==null);
        check("Invalid publication date",rejects(()->CourseService.date("2025-02-29")));
        check("Valid class time",CourseService.time("2026-09-01T09:30:00").getHour()==9);
        check("Invalid class time",rejects(()->CourseService.time("2026-09-01T25:00")));
        check("Page bounds",CourseService.page("0")==1&&CourseService.page("999999")==100000);
        System.out.printf("Total Tests: %d%nPassed: %d%nFailed: %d%nOVERALL RESULT: %s%n",total,passed,total-passed,total==passed?"PASS":"FAIL");
        if(total!=passed)System.exit(1);
    }
}
