<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" session="false" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>System Management | Integrated Academic Administration Platform</title>
<link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/system.css">
<link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/management.css">
<link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/interface.css">
</head>
<body><main class="dashboard-shell" id="management-panel">
<header class="system-banner"><h1>Integrated Academic Administration Platform</h1></header>
<div class="workspace"><c:set var="activeNavigation" value="${managementPage}"/><%@ include file="fragments/navigation.jspf" %><section class="main-panel">
<h2 class="section-title">Current Location: <c:choose><c:when test="${managementPage eq 'accounts'}">User Accounts</c:when><c:when test="${managementPage eq 'roles'}">Roles and Permissions</c:when><c:otherwise>Change Password</c:otherwise></c:choose></h2>
<div class="welcome-content management-content">
<c:if test="${not empty managementError}"><p class="error" role="alert"><c:out value="${managementError}"/></p></c:if>
<c:if test="${not empty managementNotice}"><p class="notice" id="management-success"><c:out value="${managementNotice}"/></p></c:if>
<c:choose>
<c:when test="${managementPage eq 'accounts'}">
<h3 id="account-management">User Accounts</h3><p>Create accounts for existing profiles, edit their role and status, or remove login access without deleting the profile.</p>
<div class="table-scroll"><table><thead><tr><th>Username</th><th>Type / profile</th><th>Role and status</th><th>Action</th></tr></thead><tbody>
<c:forEach var="a" items="${accounts}">
<tr data-username="<c:out value='${a.username}'/>" data-account-id="<c:out value='${a.account_id}'/>">
<td><c:out value="${a.username}"/></td><td><c:out value="${a.account_type}"/><br><c:out value="${a.owner_id}"/></td>
<td><c:out value="${a.role_id}"/><br><c:choose><c:when test="${a.enabled eq 1}">Enabled</c:when><c:otherwise>Disabled</c:otherwise></c:choose></td>
<td><c:choose><c:when test="${a.account_id eq currentUser.accountId}">Current account</c:when><c:otherwise>
<details><summary>Edit / remove</summary>
<form method="post" action="${pageContext.request.contextPath}/system/accounts" class="compact-form">
<input type="hidden" name="csrfToken" value="<c:out value='${csrfToken}'/>"><input type="hidden" name="accountId" value="<c:out value='${a.account_id}'/>">
<label>Username <input name="username" value="<c:out value='${a.username}'/>" maxlength="50" required></label>
<label>Role <select name="roleId"><c:forEach var="r" items="${roles}"><c:if test="${r.account_type eq a.account_type}"><option value="<c:out value='${r.role_id}'/>" ${r.role_id eq a.role_id ? 'selected' : ''}><c:out value="${r.role_id}"/></option></c:if></c:forEach></select></label>
<label>Status <select name="enabled"><option value="1" ${a.enabled eq 1 ? 'selected' : ''}>Enabled</option><option value="0" ${a.enabled eq 0 ? 'selected' : ''}>Disabled</option></select></label>
<button name="action" value="updateAccount">Save</button></form>
<form method="post" action="${pageContext.request.contextPath}/system/accounts" onsubmit="return confirm('Delete this login account? The profile will remain.');">
<input type="hidden" name="csrfToken" value="<c:out value='${csrfToken}'/>"><input type="hidden" name="accountId" value="<c:out value='${a.account_id}'/>"><button name="action" value="deleteAccount" class="secondary">Delete</button></form>
</details></c:otherwise></c:choose></td></tr></c:forEach></tbody></table></div>
<h3>Create account</h3>
<c:choose><c:when test="${empty owners}"><p>All existing profiles already have accounts. Create a profile first or remove an account before assigning a new one.</p></c:when><c:otherwise>
<form method="post" action="${pageContext.request.contextPath}/system/accounts" class="management-form" id="create-account-form">
<input type="hidden" name="csrfToken" value="<c:out value='${csrfToken}'/>">
<label>Username <input name="username" maxlength="50" required autocomplete="off"></label>
<label>Profile <select name="owner" required><c:forEach var="o" items="${owners}"><option value="<c:out value='${o.account_type}'/>:<c:out value='${o.owner_id}'/>"><c:out value="${o.account_type}"/> / <c:out value="${o.owner_id}"/> / <c:out value="${o.owner_name}"/></option></c:forEach></select></label>
<label>Role <select name="roleId"><c:forEach var="r" items="${roles}"><option value="<c:out value='${r.role_id}'/>"><c:out value="${r.role_id}"/> (<c:out value="${r.account_type}"/>)</option></c:forEach></select></label>
<label>Initial password <input type="password" name="newPassword" minlength="15" maxlength="128" required autocomplete="new-password"></label>
<label>Confirm password <input type="password" name="confirmPassword" minlength="15" maxlength="128" required autocomplete="new-password"></label>
<button name="action" value="createAccount">Create account</button></form></c:otherwise></c:choose>
<h3 id="administrator-reset">Reset an account password</h3>
<form method="post" action="${pageContext.request.contextPath}/system/accounts" class="management-form" id="reset-password-form">
<input type="hidden" name="csrfToken" value="<c:out value='${csrfToken}'/>">
<label>Account <select name="accountId"><c:forEach var="a" items="${accounts}"><c:if test="${a.account_id ne currentUser.accountId}"><option value="<c:out value='${a.account_id}'/>"><c:out value="${a.username}"/></option></c:if></c:forEach></select></label>
<label>Current administrator password <input type="password" name="currentPassword" required autocomplete="current-password"></label>
<label>New password <input type="password" name="newPassword" minlength="15" maxlength="128" required autocomplete="new-password"></label>
<label>Confirm password <input type="password" name="confirmPassword" minlength="15" maxlength="128" required autocomplete="new-password"></label>
<button name="action" value="resetPassword">Reset password</button></form>
</c:when>
<c:when test="${managementPage eq 'roles'}">
<h3 id="role-management">Roles and Permissions</h3><p>Permissions must match the account type. The built-in roles cannot be deleted; assigned roles must be released before deletion.</p>
<div class="table-scroll"><table><thead><tr><th>Role ID</th><th>Name</th><th>Type</th><th>Action</th></tr></thead><tbody>
<c:forEach var="r" items="${roles}"><tr data-role-id="<c:out value='${r.role_id}'/>"><td><c:out value="${r.role_id}"/></td><td><c:out value="${r.role_name}"/></td><td><c:out value="${r.account_type}"/></td><td>
<c:url var="editRoleUrl" value="/system/roles"><c:param name="role" value="${r.role_id}"/></c:url><a href="<c:out value='${editRoleUrl}'/>">Edit permissions</a>
<c:if test="${r.role_id ne 'ADMINISTRATOR' and r.role_id ne 'TEACHER' and r.role_id ne 'STUDENT'}">
<form method="post" action="${pageContext.request.contextPath}/system/roles" onsubmit="return confirm('Delete this role?');"><input type="hidden" name="csrfToken" value="<c:out value='${csrfToken}'/>"><input type="hidden" name="roleId" value="<c:out value='${r.role_id}'/>"><button name="action" value="deleteRole" class="secondary">Delete</button></form></c:if></td></tr></c:forEach></tbody></table></div>
<h3><c:choose><c:when test="${not empty selectedRole}">Edit role: <c:out value="${selectedRole.role_id}"/></c:when><c:otherwise>Create role</c:otherwise></c:choose></h3>
<form method="post" action="${pageContext.request.contextPath}/system/roles" class="management-form" id="role-form">
<input type="hidden" name="csrfToken" value="<c:out value='${csrfToken}'/>">
<c:choose><c:when test="${not empty selectedRole}"><input type="hidden" name="roleId" value="<c:out value='${selectedRole.role_id}'/>"><p>Account type: <c:out value="${selectedRole.account_type}"/></p></c:when><c:otherwise><label>Role ID <input name="roleId" maxlength="32" required></label><label>Account type <select name="accountType"><option>STUDENT</option><option>TEACHER</option><option>ADMINISTRATOR</option></select></label></c:otherwise></c:choose>
<label>Role name <input name="roleName" maxlength="50" value="<c:out value='${selectedRole.role_name}'/>" required></label>
<fieldset><legend>Permissions</legend><p>Select only permissions appropriate to the account type. For example, a student may use self-service permissions.</p><div class="permission-grid">
<c:forEach var="p" items="${catalog}"><label><input type="checkbox" name="permission" value="<c:out value='${p.permission_id}'/>" ${selectedPermissions[p.permission_id] ? 'checked' : ''}> <c:out value="${p.permission_id}"/></label></c:forEach></div></fieldset>
<button name="action" value="${empty selectedRole ? 'createRole' : 'updateRole'}">Save role</button> <a href="${pageContext.request.contextPath}/system/roles">New role</a>
</form>
</c:when>
<c:otherwise><h3 id="personal-password">Change Password</h3><p>Enter your current password and a new password of 15-128 characters. You will be signed out after a successful change.</p>
<form method="post" action="${pageContext.request.contextPath}/account/password" class="management-form" id="change-password-form">
<input type="hidden" name="csrfToken" value="<c:out value='${csrfToken}'/>">
<label>Current password <input type="password" name="currentPassword" required autocomplete="current-password"></label>
<label>New password <input type="password" name="newPassword" minlength="15" maxlength="128" required autocomplete="new-password"></label>
<label>Confirm password <input type="password" name="confirmPassword" minlength="15" maxlength="128" required autocomplete="new-password"></label>
<button name="action" value="changePassword">Change password</button></form></c:otherwise>
</c:choose></div></section></div><footer>Academic Administration</footer></main></body></html>
