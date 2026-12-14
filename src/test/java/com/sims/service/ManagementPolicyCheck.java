package com.sims.service;

import com.sims.util.CredentialStamp;
import com.sims.util.PasswordUtil;
import com.sims.model.AuthenticatedUser;
import java.util.Arrays;
import java.util.Set;

/** Checks input validation, role boundaries, and credential version handling. */
public final class ManagementPolicyCheck {
    private static int total, passed;
    @FunctionalInterface private interface Operation { void run() throws ManagementService.Rejected; }
    private static void check(String name, boolean result) {
        total++; if (result) passed++;
        System.out.println((result ? "[PASS] " : "[FAIL] ") + name);
    }
    private static boolean rejects(Operation op) {
        try { op.run(); return false; } catch (ManagementService.Rejected ex) { return ex.status()==400; }
    }
    public static void main(String[] args) throws Exception {
        check("Valid username", "Demo_001".equals(ManagementService.username("Demo_001")));
        check("Invalid username", rejects(() -> ManagementService.username("bad name")));
        check("Oversized username", rejects(() -> ManagementService.username("A".repeat(51))));
        check("Valid role ID", "STUDENT_READ".equals(ManagementService.roleId("STUDENT_READ")));
        check("Invalid role ID", rejects(() -> ManagementService.roleId("student read")));
        ManagementService.passwordPolicy("x".repeat(15),"x".repeat(15)); check("Minimum password length",true);
        ManagementService.passwordPolicy("x".repeat(128),"x".repeat(128)); check("Maximum password length",true);
        check("Short password rejection", rejects(() -> ManagementService.passwordPolicy("x".repeat(14),"x".repeat(14))));
        check("Long password rejection", rejects(() -> ManagementService.passwordPolicy("x".repeat(129),"x".repeat(129))));
        check("Password mismatch rejection", rejects(() -> ManagementService.passwordPolicy("x".repeat(15),"y".repeat(15))));
        check("Blank password rejection", rejects(() -> ManagementService.passwordPolicy(" ".repeat(15)," ".repeat(15))));
        check("Student permission subset", ManagementService.permissions("STUDENT",new String[]{"profile.read.self","password.change.self"}).size()==2);
        check("Cross-type permission rejection", rejects(() -> ManagementService.permissions("STUDENT",new String[]{"system.manage"})));
        check("Unknown permission rejection", rejects(() -> ManagementService.permissions("ADMINISTRATOR",new String[]{"unknown"})));
        check("Unknown account type rejection", rejects(() -> ManagementService.permissions("INVALID",null)));
        check("Empty permission set",ManagementService.permissions("STUDENT",null).isEmpty());
        var admin = new AuthenticatedUser(1,"admin","ADMINISTRATOR","ADMINISTRATOR","A0001","Admin",Set.of("system.manage"));
        var student = new AuthenticatedUser(2,"student","STUDENT","STUDENT","S0001","Student",Set.of("system.manage"));
        check("Administrator management access",ManagementService.canManage(admin));
        check("Student management denial",!ManagementService.canManage(student));
        char[] secret = java.util.UUID.randomUUID().toString().toCharArray();
        try {
            String h1=PasswordUtil.hashPassword(secret),h2=PasswordUtil.hashPassword(secret);
            check("Stable credential stamp",CredentialStamp.of(h1).equals(CredentialStamp.of(h1)));
            check("Changed credential stamp",!CredentialStamp.of(h1).equals(CredentialStamp.of(h2)));
        } finally { Arrays.fill(secret,'\0'); }
        System.out.printf("Total Tests: %d%nPassed: %d%nFailed: %d%n",total,passed,total-passed);
        boolean success=total==20 && passed==total;
        System.out.println("OVERALL RESULT: "+(success?"PASS":"FAIL"));
        if(!success) System.exit(1);
    }
}
