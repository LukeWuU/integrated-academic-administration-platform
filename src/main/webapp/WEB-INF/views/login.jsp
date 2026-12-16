<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" session="false" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>User Login | Integrated Academic Administration Platform</title>
    <link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/system.css">
<link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/interface.css">
</head>
<body>
<main class="login-shell">
    <header class="system-banner"><h1>Integrated Academic Administration Platform</h1></header>
    <section class="login-panel" id="login-panel">
        <h2 class="section-title">User Login</h2>
        <form method="post" action="${pageContext.request.contextPath}/login" class="login-form">
            <input type="hidden" name="csrfToken" value="<c:out value='${csrfToken}'/>">
            <c:if test="${not empty loginError}">
                <p class="error" role="alert"><c:out value="${loginError}"/></p>
            </c:if>
            <div class="form-row"><label for="username">Username</label>
                <input id="username" name="username" maxlength="50" autocomplete="username" required></div>
            <div class="form-row"><label for="password">Password</label>
                <input id="password" type="password" name="password" maxlength="1024" autocomplete="current-password" required></div>
            <div class="form-row"><label for="captcha">Verification Code</label>
                <div class="captcha-row">
                    <input id="captcha" name="captcha" maxlength="4" autocomplete="off" required aria-describedby="captcha-hint">
                    <img src="${pageContext.request.contextPath}/captcha" width="156" height="52" alt="Four-character verification code">
                    <a href="${pageContext.request.contextPath}/login">Refresh code</a>
                </div>
            </div>
            <p class="hint" id="captcha-hint">Enter the four characters shown. Codes expire after two minutes.</p>
            <p class="hint">Usernames and passwords are case-sensitive.</p>
            <div class="actions"><button type="submit">Login</button></div>
            <details class="login-help">
                <summary>Forgot username or password?</summary>
                <p>Contact your academic administrator for account recovery. Do not send your password by email.</p>
            </details>
        </form>
    </section>
    <footer>Academic Administration</footer>
</main>
</body>
</html>
