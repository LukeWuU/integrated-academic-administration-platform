package com.sims.service;

import com.sims.model.AuthenticatedUser;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.*;

/** Standalone policy and calculation checks. */
public final class MoralPolicyCheck {
    private static int total,passed;
    private static void check(String name,boolean ok){total++;if(ok)passed++;System.out.println((ok?"[PASS] ":"[FAIL] ")+name);}
    private interface Operation{void run()throws Exception;}
    private static void rejects(String name,Operation op){try{op.run();check(name,false);}catch(MoralService.Rejected e){check(name,e.status==400);}catch(Exception e){check(name,false);}}
    private static AuthenticatedUser user(String role,String... permissions){return new AuthenticatedUser(1,"test",role,role,"TEST","Test",Set.of(permissions));}
    private static BigDecimal n(String s){return new BigDecimal(s);}
    public static void main(String[] args)throws Exception{
        var a=user("ADMINISTRATOR","moral.manage");var t=user("TEACHER","moral.read.college","moral.write.college");var s=user("STUDENT","moral.read.self");
        check("Administrator manages and reads",MoralService.manage(a)&&MoralService.read(a));
        check("Administrator cannot score",!MoralService.write(a));
        check("Teacher reads and scores",MoralService.teacher(t)&&MoralService.write(t));
        check("Teacher cannot manage",!MoralService.manage(t));
        check("Read-only teacher cannot score",!MoralService.write(user("TEACHER","moral.read.college")));
        check("Write permission alone is insufficient",!MoralService.write(user("TEACHER","moral.write.college")));
        check("Student own access",MoralService.own(s)&&MoralService.read(s));
        check("Student cannot manage or score",!MoralService.manage(s)&&!MoralService.write(s));
        check("Wrong role permission rejected",!MoralService.read(user("STUDENT","moral.manage")));
        check("Anonymous rejected",!MoralService.read(null));
        check("Zero score accepted",MoralService.points("0",false).equals(n("0.00")));
        check("Maximum score accepted",MoralService.points("100",true).equals(n("100.00")));
        rejects("Zero weight rejected",()->MoralService.points("0",true));
        rejects("Negative score rejected",()->MoralService.points("-1",false));
        rejects("Excess score rejected",()->MoralService.points("100.01",false));
        rejects("Excess precision rejected",()->MoralService.points("1.001",false));
        rejects("Scientific notation rejected",()->MoralService.points("1e1",false));
        check("Legacy score normalized",MoralService.normalize(n("18.50"),n("20")).equals(n("92.50")));
        check("Comprehensive score normalized",MoralService.normalize(n("85"),n("100")).equals(n("85.00")));
        check("Teacher average",MoralService.mean(List.of(n("90"),n("80")),2).equals(n("85.00")));
        check("Missing teacher remains incomplete",MoralService.mean(List.of(n("90")),2)==null);
        check("No expected teachers remains incomplete",MoralService.mean(List.of(),0)==null);
        check("Incomplete year remains incomplete",MoralService.mean(Arrays.asList(n("90"),null),2)==null);
        check("Four-year average",MoralService.mean(List.of(n("80"),n("90"),n("85"),n("95")),4).equals(n("87.50")));
        check("Complete zero remains zero",MoralService.mean(List.of(n("0")),1).equals(n("0.00")));
        check("First semester start",MoralService.periodStart(LocalDate.of(2024,9,1),1,1).equals(LocalDate.of(2024,9,1)));
        check("Second semester start",MoralService.periodStart(LocalDate.of(2024,9,1),1,2).equals(LocalDate.of(2025,2,1)));
        check("Fourth study year",MoralService.periodStart(LocalDate.of(2024,9,1),4,1).equals(LocalDate.of(2027,9,1)));
        check("Batch parsing",MoralService.batch("S2, S1").equals(List.of("S1","S2")));
        rejects("Duplicate batch rejected",()->MoralService.batch("S1,s1"));
        rejects("Empty batch rejected",()->MoralService.batch(""));
        rejects("Invalid batch ID rejected",()->MoralService.batch("S1;S2"));
        var ids=new ArrayList<String>();for(int i=1;i<=50;i++)ids.add("S"+i);
        check("Fifty students accepted",MoralService.batch(String.join(",",ids)).size()==50);
        ids.add("S51");rejects("Oversized batch rejected",()->MoralService.batch(String.join(",",ids)));
        System.out.printf("Total Tests: %d%nPassed: %d%nFailed: %d%nOVERALL RESULT: %s%n",total,passed,total-passed,total==passed?"PASS":"FAIL");
        if(total!=passed)System.exit(1);
    }
}
