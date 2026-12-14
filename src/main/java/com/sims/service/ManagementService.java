package com.sims.service;

import com.sims.config.PermissionCatalog;
import com.sims.dao.UserAccountDao;
import com.sims.model.AuthenticatedUser;
import com.sims.util.CredentialStamp;
import com.sims.util.DatabaseConnection;
import com.sims.util.PasswordUtil;
import java.sql.*;
import java.util.*;

/** Transactional account, role, and password operations. */
public final class ManagementService {
    private static final Set<String> TYPES = Set.of("ADMINISTRATOR", "TEACHER", "STUDENT");
    private final UserAccountDao dao = new UserAccountDao();

    public static final class Rejected extends Exception {
        private final int status;
        public Rejected(int status, String message) { super(message); this.status = status; }
        public int status() { return status; }
    }
    private static Rejected bad(String message) { return new Rejected(400, message); }
    private static Rejected forbidden() { return new Rejected(403, "Access denied."); }
    private static String value(Map<String,String[]> p, String key) {
        String[] values = p.get(key);
        return values != null && values.length == 1 && values[0] != null ? values[0] : "";
    }
    static String username(String value) throws Rejected {
        if (!value.matches("[A-Za-z0-9_.-]{1,50}")) throw bad("Enter a valid username (1-50 letters, digits, dots, hyphens or underscores).");
        return value;
    }
    static String roleId(String value) throws Rejected {
        if (!value.matches("[A-Z][A-Z0-9_]{0,31}")) throw bad("Enter a valid role ID (uppercase letters, digits or underscores).");
        return value;
    }
    private static String roleName(String name) throws Rejected {
        if (name.isBlank() || name.length() > 50) throw bad("Enter a role name (1-50 characters).");
        return name;
    }
    private static long accountId(String text) throws Rejected {
        try { long id = Long.parseLong(text); if (id > 0) return id; }
        catch (NumberFormatException ignored) { }
        throw bad("Invalid account ID.");
    }
    static void passwordPolicy(String password, String confirm) throws Rejected {
        if (password.length() < 15 || password.length() > 128 || password.isBlank() || !password.equals(confirm))
            throw bad("New passwords must match and contain 15-128 characters.");
    }
    static Set<String> permissions(String type, String[] submitted) throws Rejected {
        if (!TYPES.contains(type)) throw bad("Invalid account type.");
        Set<String> selected = new TreeSet<>();
        if (submitted != null) Collections.addAll(selected, submitted);
        if (!PermissionCatalog.ROLE_PERMISSIONS.get(type).containsAll(selected))
            throw bad("Permission is not permitted for this account type.");
        return selected;
    }
    private static PreparedStatement statement(Connection c, String sql, Object... args) throws SQLException {
        PreparedStatement ps = c.prepareStatement(sql);
        try { for (int i = 0; i < args.length; i++) ps.setObject(i + 1, args[i]); return ps; }
        catch (SQLException ex) { ps.close(); throw ex; }
    }
    private static int update(Connection c, String sql, Object... args) throws SQLException {
        try (PreparedStatement ps = statement(c, sql, args)) { return ps.executeUpdate(); }
    }
    private static List<Map<String,Object>> query(Connection c, String sql, Object... args) throws SQLException {
        List<Map<String,Object>> rows = new ArrayList<>();
        try (PreparedStatement ps = statement(c, sql, args); ResultSet rs = ps.executeQuery()) {
            ResultSetMetaData md = rs.getMetaData();
            while (rs.next()) {
                Map<String,Object> row = new LinkedHashMap<>();
                for (int i = 1; i <= md.getColumnCount(); i++) row.put(md.getColumnLabel(i), rs.getObject(i));
                rows.add(row);
            }
        }
        return rows;
    }
    private static Map<String,Object> one(Connection c, String sql, Object... args) throws SQLException, Rejected {
        List<Map<String,Object>> rows = query(c, sql, args);
        if (rows.size() != 1) throw bad("The requested record does not exist.");
        return rows.get(0);
    }
    private static String roleType(Connection c, String id) throws SQLException, Rejected {
        return (String) one(c, "SELECT account_type FROM role_info WHERE role_id=?", roleId(id)).get("account_type");
    }
    private static Map<String,Object> target(Connection c, AuthenticatedUser actor, long id) throws SQLException, Rejected {
        if (id == actor.accountId()) throw bad("Use the personal password page for your own account. Your active administrator account cannot be edited or deleted here.");
        return one(c, "SELECT account_type FROM user_account WHERE account_id=? FOR UPDATE", id);
    }
    private static String newHash(Map<String,String[]> p) throws Rejected {
        String password = value(p,"newPassword");
        passwordPolicy(password, value(p,"confirmPassword"));
        char[] chars = password.toCharArray();
        try { return PasswordUtil.hashPassword(chars); }
        finally { Arrays.fill(chars, '\0'); }
    }
    private static void verifyCurrent(UserAccountDao.Account actor, Map<String,String[]> p) throws Rejected {
        char[] secret = value(p,"currentPassword").toCharArray();
        try { if (!PasswordUtil.verifyPassword(secret, actor.passwordHash())) throw bad("Current password is incorrect."); }
        finally { Arrays.fill(secret, '\0'); }
    }
    private static void replacePermissions(Connection c, String role, Set<String> ids) throws SQLException {
        update(c,"DELETE FROM role_permission WHERE role_id=?",role);
        for (String id : ids) update(c,"INSERT INTO role_permission(role_id,permission_id) VALUES (?,?)",role,id);
    }
    public static boolean canManage(AuthenticatedUser user) {
        return user != null && "ADMINISTRATOR".equals(user.accountType()) && user.hasPermission("system.manage");
    }
    public Map<String,Object> page(AuthenticatedUser actor, String page, String selectedRole) throws SQLException, Rejected {
        if (!canManage(actor)) throw forbidden();
        Map<String,Object> data = new HashMap<>();
        try (Connection c = DatabaseConnection.getConnection()) {
            data.put("roles",query(c,"SELECT role_id,role_name,account_type FROM role_info ORDER BY account_type,role_id"));
            if ("accounts".equals(page)) {
                data.put("accounts",query(c,"""
                    SELECT account_id,username,role_id,account_type,enabled,
                           COALESCE(student_id,teacher_id,administrator_id) AS owner_id
                    FROM user_account ORDER BY account_id
                    """));
                data.put("owners",query(c,"""
                    SELECT 'STUDENT' AS account_type,s.student_id AS owner_id,s.student_name AS owner_name FROM student_info s
                    WHERE NOT EXISTS (SELECT 1 FROM user_account a WHERE a.student_id=s.student_id)
                    UNION ALL SELECT 'TEACHER',t.teacher_id,t.teacher_name FROM teacher_info t
                    WHERE NOT EXISTS (SELECT 1 FROM user_account a WHERE a.teacher_id=t.teacher_id)
                    UNION ALL SELECT 'ADMINISTRATOR',d.administrator_id,d.administrator_name FROM administrator_info d
                    WHERE NOT EXISTS (SELECT 1 FROM user_account a WHERE a.administrator_id=d.administrator_id)
                    ORDER BY account_type,owner_id
                    """));
            } else {
                data.put("catalog",query(c,"SELECT permission_id,permission_name FROM permission_info ORDER BY permission_id"));
                if (selectedRole != null && !selectedRole.isBlank()) {
                    data.put("selectedRole",one(c,"SELECT role_id,role_name,account_type FROM role_info WHERE role_id=?",roleId(selectedRole)));
                    Map<String,Boolean> selected = new HashMap<>();
                    for (Map<String,Object> row : query(c,"SELECT permission_id FROM role_permission WHERE role_id=?",selectedRole))
                        selected.put((String)row.get("permission_id"),true);
                    data.put("selectedPermissions",selected);
                }
            }
        }
        return data;
    }

    /** All application management writes serialize on a stable role row. */
    public void write(AuthenticatedUser actor, String stamp, String action, Map<String,String[]> p)
            throws SQLException, Rejected {
        if (actor == null) throw forbidden();
        try (Connection c = DatabaseConnection.getConnection()) {
            c.setAutoCommit(false);
            try {
                one(c,"SELECT role_id FROM role_info WHERE role_id='ADMINISTRATOR' FOR UPDATE");
                UserAccountDao.Account live = dao.findByUsername(c,actor.username()).orElseThrow(ManagementService::forbidden);
                if (!live.enabled() || !actor.equals(live.user()) || !CredentialStamp.of(live.passwordHash()).equals(stamp)) throw forbidden();
                if ("changePassword".equals(action)) {
                    if (!actor.hasPermission("password.change.self")) throw forbidden();
                    verifyCurrent(live,p);
                    if (value(p,"currentPassword").equals(value(p,"newPassword"))) throw bad("Choose a different password.");
                    update(c,"UPDATE user_account SET password_hash=? WHERE account_id=?",newHash(p),actor.accountId());
                } else {
                    if (!canManage(actor)) throw forbidden();
                    switch (action) {
                        case "createAccount" -> {
                            String user = username(value(p,"username"));
                            String role = roleId(value(p,"roleId"));
                            String type = roleType(c,role);
                            String[] owner = value(p,"owner").split(":",2);
                            if (owner.length != 2 || !type.equals(owner[0]) || owner[1].isBlank() || owner[1].length()>16) throw bad("Select a profile matching the role account type.");
                            update(c,"INSERT INTO user_account(username,password_hash,role_id,account_type,student_id,teacher_id,administrator_id,enabled) VALUES (?,?,?,?,?,?,?,1)",
                                    user,newHash(p),role,type,"STUDENT".equals(type)?owner[1]:null,"TEACHER".equals(type)?owner[1]:null,"ADMINISTRATOR".equals(type)?owner[1]:null);
                        }
                        case "updateAccount" -> {
                            long id = accountId(value(p,"accountId"));
                            Map<String,Object> row = target(c,actor,id);
                            String role = roleId(value(p,"roleId"));
                            if (!row.get("account_type").equals(roleType(c,role))) throw bad("Role account type must match the profile.");
                            String enabled = value(p,"enabled");
                            if (!Set.of("0","1").contains(enabled)) throw bad("Invalid account state.");
                            update(c,"UPDATE user_account SET username=?,role_id=?,enabled=? WHERE account_id=?",username(value(p,"username")),role,Integer.parseInt(enabled),id);
                        }
                        case "deleteAccount" -> {
                            long id = accountId(value(p,"accountId")); target(c,actor,id);
                            update(c,"DELETE FROM user_account WHERE account_id=?",id);
                        }
                        case "resetPassword" -> {
                            long id = accountId(value(p,"accountId")); target(c,actor,id); verifyCurrent(live,p);
                            update(c,"UPDATE user_account SET password_hash=? WHERE account_id=?",newHash(p),id);
                        }
                        case "createRole" -> {
                            String role = roleId(value(p,"roleId")), type = value(p,"accountType");
                            Set<String> ids = permissions(type,p.get("permission"));
                            update(c,"INSERT INTO role_info(role_id,role_name,account_type) VALUES (?,?,?)",role,roleName(value(p,"roleName")),type);
                            replacePermissions(c,role,ids);
                        }
                        case "updateRole" -> {
                            String role = roleId(value(p,"roleId")); String type = roleType(c,role);
                            Set<String> ids = permissions(type,p.get("permission"));
                            if (("ADMINISTRATOR".equals(role) || actor.roleId().equals(role)) && !ids.containsAll(Set.of("system.manage","password.change.self")))
                                throw bad("The administrator management and password permissions must be retained.");
                            update(c,"UPDATE role_info SET role_name=? WHERE role_id=?",roleName(value(p,"roleName")),role);
                            replacePermissions(c,role,ids);
                        }
                        case "deleteRole" -> {
                            String role = roleId(value(p,"roleId"));
                            if (TYPES.contains(role) || actor.roleId().equals(role)) throw bad("Built-in or active administrator roles cannot be deleted.");
                            one(c,"SELECT role_id FROM role_info WHERE role_id=?",role);
                            if (!query(c,"SELECT account_id FROM user_account WHERE role_id=? LIMIT 1",role).isEmpty()) throw new Rejected(409,"Role is assigned to an account.");
                            update(c,"DELETE FROM role_permission WHERE role_id=?",role);
                            update(c,"DELETE FROM role_info WHERE role_id=?",role);
                        }
                        default -> throw bad("Invalid operation.");
                    }
                }
                c.commit();
            } catch (SQLException | Rejected | RuntimeException ex) {
                c.rollback(); throw ex;
            }
        }
    }
}
