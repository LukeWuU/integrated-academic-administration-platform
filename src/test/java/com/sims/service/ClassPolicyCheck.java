package com.sims.service;

import com.sims.model.AuthenticatedUser;
import java.util.Set;

public final class ClassPolicyCheck {
    private static int total,passed;
    private static void check(String name,boolean ok){total++;if(ok)passed++;System.out.println((ok?"[PASS] ":"[FAIL] ")+name);}
    private interface Operation{void run()throws Exception;}
    private static boolean rejects(Operation o){try{o.run();return false;}catch(ClassService.Rejected e){return e.status==400;}catch(Exception e){return false;}}
    private static AuthenticatedUser user(String type,String permission){return new AuthenticatedUser(1,"test",type,type,"test","Test",Set.of(permission));}
    public static void main(String[] args)throws Exception{
        check("Administrator management",ClassService.admin(user("ADMINISTRATOR","organization.manage")));
        check("Administrator without permission denied",!ClassService.read(user("ADMINISTRATOR","student.manage")));
        check("Teacher assigned read",ClassService.teacher(user("TEACHER","student.read.assigned")));
        check("Teacher management denied",!ClassService.admin(user("TEACHER","organization.manage")));
        check("Student own read",ClassService.student(user("STUDENT","student.read.self")));
        check("Student management denied",!ClassService.admin(user("STUDENT","organization.manage")));
        check("Wrong teacher permission denied",!ClassService.read(user("TEACHER","student.read.self")));
        check("Wrong student permission denied",!ClassService.read(user("STUDENT","student.read.assigned")));
        check("Anonymous denied",!ClassService.read(null));
        check("Valid college identifier",ClassService.validId("CO001",10));
        check("Valid major identifier",ClassService.validId("MJ000001",8));
        check("Valid class identifier",ClassService.validId("CL0001",6));
        check("Oversized class identifier",!ClassService.validId("CL00001",6));
        check("Invalid identifier",!ClassService.validId("CL 001",6));
        check("Empty identifier",!ClassService.validId("",6));
        check("Required name",rejects(()->ClassService.text(" ",100,true)));
        check("Text length",rejects(()->ClassService.text("X".repeat(101),100,true)));
        check("Optional remarks",ClassService.text(null,200,false).isEmpty());
        check("Text trimming",ClassService.text(" Class ",100,true).equals("Class"));
        check("Page bounds and default",ClassService.page("0")==1&&ClassService.page("999999")==100000&&ClassService.page("invalid")==1);
        System.out.printf("Total Tests: %d%nPassed: %d%nFailed: %d%nOVERALL RESULT: %s%n",total,passed,total-passed,total==passed?"PASS":"FAIL");
        if(total!=passed)System.exit(1);
    }
}
