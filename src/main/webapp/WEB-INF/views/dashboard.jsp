<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" session="false" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>System Home | Integrated Academic Administration Platform</title>
    <link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/system.css">
<link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/interface.css">
</head>
<body>
<main class="dashboard-shell" id="dashboard-panel">
    <header class="system-banner"><h1>Integrated Academic Administration Platform</h1></header>
    <div class="workspace">
        <c:set var="activeNavigation" value="${systemOverview ? 'system' : 'home'}"/><%@ include file="fragments/navigation.jspf" %>
        <section class="main-panel">
            <h2 class="section-title">Current Location: <c:choose><c:when test="${systemOverview}">System Management</c:when><c:otherwise>System Home</c:otherwise></c:choose></h2>
            <div class="welcome-content">
                <c:choose>
                    <c:when test="${systemOverview}">
                        <h3 id="system-overview">System Management</h3>
                        <p>Manage application access and account settings.</p>
                        <p><a id="accounts-link" href="${pageContext.request.contextPath}/system/accounts">User Accounts</a></p>
                        <p><a id="roles-link" href="${pageContext.request.contextPath}/system/roles">Roles and Permissions</a></p>
                        <p><a href="${pageContext.request.contextPath}/dashboard">Return to System Home</a></p>
                    </c:when>
                    <c:otherwise><h3>Welcome, <c:out value="${currentUser.displayName}"/>!</h3></c:otherwise>
                </c:choose>
                <dl>
                    <dt>Username</dt><dd id="current-username"><c:out value="${currentUser.username}"/></dd>
                    <dt>Role</dt><dd id="current-role"><c:out value="${currentUser.roleId}"/></dd>
                </dl>
            </div>
        </section>
    </div>
    <footer>Academic Administration</footer>
</main>
</body>
</html>
