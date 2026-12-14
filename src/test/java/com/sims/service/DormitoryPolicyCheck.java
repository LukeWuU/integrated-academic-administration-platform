package com.sims.service;

import com.sims.model.AuthenticatedUser;
import java.math.BigDecimal;
import java.util.Set;

public final class DormitoryPolicyCheck {
    private static int total,passed;
    private static void check(String name,boolean ok){total++;if(ok)passed++;System.out.println((ok?"[PASS] ":"[FAIL] ")+name);}
    private interface Operation{void run()throws Exception;}
    private static boolean rejects(Operation o){try{o.run();return false;}catch(DormitoryService.Rejected e){return e.status==400;}catch(Exception e){return false;}}
    private static AuthenticatedUser user(String type,String permission){return new AuthenticatedUser(1,"test",type,type,"test","Test",Set.of(permission));}
    public static void main(String[] args)throws Exception{
        check("Administrator room management",DormitoryService.manage(user("ADMINISTRATOR","organization.manage")));
        check("Administrator assignment management",DormitoryService.assign(user("ADMINISTRATOR","student.manage")));
        check("Assignment-only administrator cannot edit rooms",!DormitoryService.manage(user("ADMINISTRATOR","student.manage")));
        check("Organization-only administrator cannot assign",!DormitoryService.assign(user("ADMINISTRATOR","organization.manage")));
        check("Teacher assigned read",DormitoryService.teacher(user("TEACHER","student.read.assigned")));
        check("Teacher management denied",!DormitoryService.manage(user("TEACHER","organization.manage")));
        check("Student own read",DormitoryService.student(user("STUDENT","student.read.self")));
        check("Student assignment denied",!DormitoryService.assign(user("STUDENT","student.manage")));
        check("Wrong student permission denied",!DormitoryService.read(user("STUDENT","student.read.assigned")));
        check("Anonymous denied",!DormitoryService.read(null));
        check("Valid room identifier",DormitoryService.validId("D0001",5));
        check("Oversized room identifier",!DormitoryService.validId("D00001",5));
        check("Invalid identifier",!DormitoryService.validId("D 001",5));
        check("Required text",rejects(()->DormitoryService.text(" ",20,true)));
        check("Text length",rejects(()->DormitoryService.text("X".repeat(21),20,true)));
        check("Optional area",DormitoryService.decimal("",false)==null);
        check("Positive decimal area",DormitoryService.decimal("24.50",false).compareTo(new BigDecimal("24.50"))==0);
        check("Zero area denied",rejects(()->DormitoryService.decimal("0",false)));
        check("Negative area denied",rejects(()->DormitoryService.decimal("-1",false)));
        check("Excess area precision denied",rejects(()->DormitoryService.decimal("24.001",false)));
        check("Maximum area",DormitoryService.decimal("999999.99",false).compareTo(new BigDecimal("999999.99"))==0);
        check("Excess area size denied",rejects(()->DormitoryService.decimal("1000000",false)));
        check("Zero rating allowed",DormitoryService.decimal("0",true).signum()==0);
        check("Maximum rating allowed",DormitoryService.eligible(DormitoryService.decimal("100",true)));
        check("Excess rating denied",rejects(()->DormitoryService.decimal("100.01",true)));
        check("Blank rating denied",rejects(()->DormitoryService.decimal("",true)));
        check("Good rating boundary",DormitoryService.eligible(new BigDecimal("80"))&&!DormitoryService.eligible(new BigDecimal("79.99"))&&!DormitoryService.eligible(null));
        check("Page bounds and default",DormitoryService.page("0")==1&&DormitoryService.page("999999")==100000&&DormitoryService.page("invalid")==1);
        System.out.printf("Total Tests: %d%nPassed: %d%nFailed: %d%nOVERALL RESULT: %s%n",total,passed,total-passed,total==passed?"PASS":"FAIL");
        if(total!=passed)System.exit(1);
    }
}
