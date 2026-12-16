<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>System Status</title>

    <link rel="stylesheet"
          href="${pageContext.request.contextPath}/assets/css/health.css">
</head>
<body>

<main class="status-container">

    <header class="status-header">
        <h1><c:out value="${applicationName}"/></h1>
        <p>Application Health and Runtime Status</p>
    </header>

    <section class="status-content">

        <div class="status-banner">
            <c:out value="${applicationStatus}"/>
        </div>

        <table class="status-table">
            <tbody>
                <tr>
                    <th>Application Version</th>
                    <td><c:out value="${applicationVersion}"/></td>
                </tr>
                <tr>
                    <th>Application Status</th>
                    <td><c:out value="${applicationStatus}"/></td>
                </tr>
                <tr>
                    <th>Servlet Controller</th>
                    <td><c:out value="${controllerStatus}"/></td>
                </tr>
                <tr>
                    <th>JSP View</th>
                    <td>AVAILABLE</td>
                </tr>
                <tr>
                    <th>Server Time (UTC)</th>
                    <td><c:out value="${serverTime}"/></td>
                </tr>
            </tbody>
        </table>

        <p class="status-message">
            The web application is running successfully.
        </p>

    </section>

    <footer class="status-footer">
        Integrated Academic Administration Platform
    </footer>

</main>

</body>
</html>
