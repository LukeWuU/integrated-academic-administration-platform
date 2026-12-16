<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" session="false" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<% response.setHeader("Cache-Control", "no-store"); %>
<c:set var="errorCode" value="${requestScope['javax.servlet.error.status_code']}"/>
<!DOCTYPE html>
<html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Request Error | Integrated Academic Administration Platform</title>
<link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/system.css">
<link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/interface.css">
</head><body><main class="login-shell" id="application-error-page">
<header class="system-banner"><h1>Integrated Academic Administration Platform</h1></header>
<section class="error-page-content"><h2 id="error-status">HTTP <c:out value="${errorCode}"/></h2>
<c:choose>
<c:when test="${errorCode eq 400}"><h3>Invalid request</h3><p>Check the submitted information and try again.</p></c:when>
<c:when test="${errorCode eq 403}"><h3>Access denied</h3><p>You are not authorized to perform this request.</p></c:when>
<c:when test="${errorCode eq 404}"><h3>Resource not found</h3><p>The requested resource is unavailable.</p></c:when>
<c:when test="${errorCode eq 405}"><h3>Method not allowed</h3><p>Use the application controls to complete this operation.</p></c:when>
<c:when test="${errorCode eq 429}"><h3>Too many requests</h3><p>Try again later.</p></c:when>
<c:when test="${errorCode eq 503}"><h3>Service unavailable</h3><p>Try again later or contact your administrator.</p></c:when>
<c:otherwise><h3>Request could not be completed</h3><p>Try again or contact your administrator.</p></c:otherwise>
</c:choose>
<p><a href="${pageContext.request.contextPath}/dashboard">Return to System Home</a></p>
<p><a href="${pageContext.request.contextPath}/login">Return to Login</a></p>
</section><footer>Academic Administration</footer></main></body></html>
