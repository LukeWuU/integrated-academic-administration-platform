package com.sims.config;

import java.util.List;
import java.util.Map;
import java.util.TreeMap;

/** Defines the initial application role and permission policy. */
public final class PermissionCatalog {
    public static final Map<String, List<String>> ROLE_PERMISSIONS = Map.of(
        "ADMINISTRATOR", List.of(
            "profile.read.self", "password.change.self", "system.manage",
            "organization.manage", "student.manage", "teacher.manage",
            "course.manage", "grade.manage", "status.manage",
            "finance.manage", "moral.manage"),
        "TEACHER", List.of(
            "profile.read.self", "password.change.self", "student.read.assigned",
            "course.read.assigned", "grade.read.assigned", "grade.write.assigned",
            "moral.read.college", "moral.write.college", "status.read.assigned"),
        "STUDENT", List.of(
            "profile.read.self", "password.change.self", "student.read.self",
            "course.read.self", "grade.read.self", "status.read.self",
            "finance.read.self", "moral.read.self")
    );

    private PermissionCatalog() { }

    public static Map<String, String> permissions() {
        Map<String, String> result = new TreeMap<>();
        ROLE_PERMISSIONS.values().forEach(list -> list.forEach(id ->
            result.put(id, id.replace('.', ' '))));
        return Map.copyOf(result);
    }
}
