package com.sims.model;

import java.util.Set;

/** Represents an authenticated identity without password credentials. */
public record AuthenticatedUser(long accountId, String username, String roleId,
        String accountType, String ownerId, String displayName, Set<String> permissions) {

    public AuthenticatedUser {
        permissions = Set.copyOf(permissions);
    }

    public boolean hasPermission(String permission) {
        return permission != null && permissions.contains(permission);
    }

    public long getAccountId() { return accountId; }
    public String getUsername() { return username; }
    public String getRoleId() { return roleId; }
    public String getAccountType() { return accountType; }
    public String getOwnerId() { return ownerId; }
    public String getDisplayName() { return displayName; }
    public Set<String> getPermissions() { return permissions; }
}
