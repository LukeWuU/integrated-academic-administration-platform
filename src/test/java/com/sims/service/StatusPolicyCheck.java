package com.sims.service;

import com.sims.model.AuthenticatedUser;
import java.time.LocalDate;
import java.util.*;

/** Checks academic and finance policies without connecting to a database. */
public final class StatusPolicyCheck {
    private static int total, passed;
    private static AuthenticatedUser user(String type,String... permissions){return new AuthenticatedUser(1,"fixture",type,type,"fixture","Fixture",Set.of(permissions));}
    private static void check(String name,boolean ok){total++;if(ok)passed++;System.out.println((ok?"[PASS] ":"[FAIL] ")+name);}
    @FunctionalInterface private interface Operation { void run() throws Exception; }
    private static boolean rejects(Operation op){try{op.run();return false;}catch(StatusService.Rejected e){return e.status==400;}catch(Exception e){return false;}}
    public static void main(String[] args)throws Exception{
        var admin=user("ADMINISTRATOR","status.manage","finance.manage");
        var academic=user("ADMINISTRATOR","status.manage");var money=user("ADMINISTRATOR","finance.manage");
        var teacher=user("TEACHER","status.read.assigned");var student=user("STUDENT","status.read.self","finance.read.self");
        check("Administrator academic management",StatusService.manage(admin));
        check("Administrator finance management",StatusService.finance(admin));
        check("Academic permission does not grant finance",!StatusService.finance(academic));
        check("Finance permission does not grant academic management",!StatusService.manage(money));
        check("Teacher assigned read",StatusService.teacher(teacher));
        check("Teacher management denied",!StatusService.manage(teacher)&&!StatusService.finance(teacher));
        check("Teacher without academic permission denied",!StatusService.read(user("TEACHER","student.read.assigned")));
        check("Student own status",StatusService.ownStatus(student));
        check("Student own finance",StatusService.ownFinance(student));
        check("Student management denied",!StatusService.manage(student)&&!StatusService.finance(student));
        check("Wrong role permission denied",!StatusService.read(user("STUDENT","status.manage","finance.manage")));
        check("Anonymous denied",!StatusService.read(null));
        check("Valid student identifier",StatusService.validId("S20240001",16));
        check("Invalid identifier",!StatusService.validId("S'01",16));
        check("Oversized identifier",!StatusService.validId("A".repeat(17),16));
        check("Required text",rejects(()->StatusService.text(" ",50,true)));
        check("Text length",rejects(()->StatusService.text("A".repeat(51),50,false)));
        check("Text trimming",StatusService.text(" a ",50,true).equals("a"));
        check("Optional date",StatusService.date("",false)==null);
        check("Required date",rejects(()->StatusService.date("",true)));
        check("Valid leap date",StatusService.date("2024-02-29",true).equals(LocalDate.of(2024,2,29)));
        check("Invalid leap date",rejects(()->StatusService.date("2025-02-29",true)));
        check("Graduation date order",rejects(()->StatusService.dates(LocalDate.of(2025,1,1),LocalDate.of(2024,1,1))));
        check("Zero amount allowed",StatusService.amount("0").signum()==0);
        check("Maximum amount",StatusService.amount("99999999.99").toPlainString().equals("99999999.99"));
        check("Negative amount denied",rejects(()->StatusService.amount("-1")));
        check("Excess precision denied",rejects(()->StatusService.amount("1.001")));
        check("Excess amount denied",rejects(()->StatusService.amount("100000000")));
        String[] fifty=new String[50];for(int i=0;i<50;i++)fifty[i]="S"+i;
        check("Fifty-record batch allowed",StatusService.batch(fifty).size()==50);
        check("Oversized batch denied",rejects(()->StatusService.batch(new String[51])));
        check("Duplicate batch record denied",rejects(()->StatusService.batch(new String[]{"S1","S1"})));
        check("Empty batch denied",rejects(()->StatusService.batch(new String[0])));
        check("Page bounds and default",StatusService.page("-1")==1&&StatusService.page("bad")==1&&StatusService.page("100001")==100000);
        System.out.printf("Total Tests: %d%nPassed: %d%nFailed: %d%nOVERALL RESULT: %s%n",total,passed,total-passed,total==passed?"PASS":"FAIL");
        if(total!=passed)System.exit(1);
    }
}
