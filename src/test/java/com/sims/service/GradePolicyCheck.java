package com.sims.service;
import com.sims.model.AuthenticatedUser;
import java.util.Set;
import java.io.*;
import java.util.zip.*;
import java.nio.charset.StandardCharsets;
public final class GradePolicyCheck {
    private static int total,passed;
    private static void check(String label,boolean ok){total++;if(ok)passed++;System.out.println((ok?"[PASS] ":"[FAIL] ")+label);}
    private static AuthenticatedUser user(String type,String... p){return new AuthenticatedUser(1,"test",type,type,"test","Test",Set.of(p));}
    private static boolean invalid(String value){try{GradeService.score(value);return false;}catch(GradeService.Rejected e){return true;}}
    public static void main(String[] args)throws Exception{
        check("Administrator management",GradeService.admin(user("ADMINISTRATOR","grade.manage")));
        check("Missing administrator permission",!GradeService.read(user("ADMINISTRATOR")));
        check("Teacher read",GradeService.teacher(user("TEACHER","grade.read.assigned")));
        check("Teacher write",GradeService.writer(user("TEACHER","grade.read.assigned","grade.write.assigned")));
        check("Read-only teacher",!GradeService.writer(user("TEACHER","grade.read.assigned")));
        check("Student read",GradeService.student(user("STUDENT","grade.read.self")));
        check("Cross-type management denied",!GradeService.admin(user("STUDENT","grade.manage")));
        check("Anonymous denied",!GradeService.read(null));
        check("Zero score",GradeService.score("0").toPlainString().equals("0.00"));
        check("Maximum score",GradeService.score("100").toPlainString().equals("100.00"));
        check("Decimal score",GradeService.score("92.25").toPlainString().equals("92.25"));
        check("Above maximum",invalid("100.01"));check("Negative score",invalid("-1"));check("Excess precision",invalid("95.123"));check("Empty score",invalid(""));
        check("Seven-day window",GradeService.withinWindow(604800));check("Expired correction",!GradeService.withinWindow(604801));check("Future entry rejected",!GradeService.withinWindow(-1));
        check("Valid identifier",GradeService.validId("S20240001",16));check("Invalid identifier",!GradeService.validId("a'b",16));check("Page bounds",GradeService.page("-1")==1&&GradeService.page("x")==1);
        try{GradeWorkbook.read(new ByteArrayInputStream(new byte[0]));check("Invalid workbook rejection",false);}catch(GradeService.Rejected e){check("Invalid workbook rejection",true);}
        if(args.length==1){try(var in=new FileInputStream(args[0])){check("Valid workbook import",GradeWorkbook.read(in).size()==2);}}
        System.out.printf("Total Tests: %d%nPassed: %d%nFailed: %d%nOVERALL RESULT: %s%n",total,passed,total-passed,total==passed?"PASS":"FAIL");if(total!=passed)System.exit(1);
    }
}
