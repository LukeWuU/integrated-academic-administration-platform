<%@ page contentType="text/html;charset=UTF-8" pageEncoding="UTF-8" session="false" %>
<%@ taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core" %>
<!DOCTYPE html>
<html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Student Information | Integrated Academic Administration Platform</title>
<link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/system.css">
<link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/management.css">
<link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/students.css">
<link rel="stylesheet" href="${pageContext.request.contextPath}/assets/css/interface.css">
</head><body><main class="dashboard-shell" id="student-panel">
<header class="system-banner"><h1>Integrated Academic Administration Platform</h1></header>
<div class="workspace"><c:set var="activeNavigation" value="students"/><%@ include file="fragments/navigation.jspf" %><section class="main-panel"><h2 class="section-title">Current Location: Student Information</h2>
<div class="welcome-content management-content student-content">
<h3>Student Information</h3>
<c:if test="${not empty studentError}"><p class="error" role="alert"><c:out value="${studentError}"/></p></c:if>
<c:if test="${not empty studentNotice}"><p class="notice" id="student-success"><c:out value="${studentNotice}"/></p></c:if>
<c:choose><c:when test="${canManageStudents}"><p>Search, add, edit or delete student profiles. Login accounts are maintained separately.</p></c:when><c:when test="${currentUser.accountType eq 'TEACHER'}"><p>View students in your assigned classes.</p></c:when><c:otherwise><p>View your own student profile.</p></c:otherwise></c:choose>
<form method="get" action="${pageContext.request.contextPath}/students" class="student-search">
<label>Student ID or name <input name="q" maxlength="100" value="<c:out value='${q}'/>"></label>
<label>College ID <input name="college_id" maxlength="32" value="<c:out value='${college_idFilter}'/>"></label>
<label>Major ID <input name="major_id" maxlength="32" value="<c:out value='${major_idFilter}'/>"></label>
<label>Class ID <input name="class_id" maxlength="32" value="<c:out value='${class_idFilter}'/>"></label>
<label>Dormitory ID <input name="dormitory_id" maxlength="32" value="<c:out value='${dormitory_idFilter}'/>"></label>
<div><button type="submit">Search</button> <a href="${pageContext.request.contextPath}/students">Clear</a></div>
</form>
<div class="table-scroll"><table id="student-table"><thead><tr><th>Student name</th><th>Student ID</th><c:forEach var="f" items="${listFields}"><th><c:out value="${f.label}"/></th></c:forEach><th>Major</th><th>Class</th><th>College</th><th>Action</th></tr></thead><tbody>
<c:forEach var="s" items="${students}"><tr data-student-id="<c:out value='${s.student_id}'/>"><td><c:out value="${s.student_name}"/></td><td><c:out value="${s.student_id}"/></td><c:forEach var="f" items="${listFields}"><td><c:out value="${s[f.name]}"/></td></c:forEach><td><c:out value="${s.major_name}"/></td><td><c:out value="${s.class_name}"/></td><td><c:out value="${s.college_name}"/></td><td>
<c:url var="detailUrl" value="/students"><c:param name="id" value="${s.student_id}"/></c:url><a href="<c:out value='${detailUrl}'/>">${canManageStudents ? 'View / edit' : 'View'}</a>
<c:if test="${canManageStudents}"><form method="post" action="${pageContext.request.contextPath}/students" onsubmit="return confirm('Delete this student profile?');"><input type="hidden" name="csrfToken" value="<c:out value='${csrfToken}'/>"><input type="hidden" name="student_id" value="<c:out value='${s.student_id}'/>"><button class="secondary" name="action" value="delete">Delete</button></form></c:if>
</td></tr></c:forEach>
<c:if test="${empty students}"><tr><td colspan="${6 + listFieldCount}">No matching student records.</td></tr></c:if></tbody></table></div>
<div class="pagination"><span id="student-count"><c:out value="${total}"/> records</span> | <span id="student-page">Page <c:out value="${pageNumber}"/> of <c:out value="${pages}"/></span>
<c:forEach var="p" items="${pageLinks}">
<c:if test="${p ge 1 and p le pages and p ne pageNumber}"><c:url var="pageUrl" value="/students"><c:param name="page" value="${p}"/><c:param name="q" value="${q}"/><c:param name="college_id" value="${college_idFilter}"/><c:param name="major_id" value="${major_idFilter}"/><c:param name="class_id" value="${class_idFilter}"/><c:param name="dormitory_id" value="${dormitory_idFilter}"/></c:url><a href="<c:out value='${pageUrl}'/>">Page <c:out value="${p}"/></a> </c:if>
</c:forEach></div>
<c:if test="${not empty selected}"><h3>Student Profile: <c:out value="${selected.student_id}"/></h3><dl id="student-detail">
<c:forEach var="f" items="${fields}"><dt><c:out value="${f.label}"/></dt><dd><c:out value="${selected[f.name]}"/></dd></c:forEach>
<dt>College</dt><dd><c:out value="${selected.college_name}"/></dd><dt>Major</dt><dd><c:out value="${selected.major_name}"/></dd><dt>Class</dt><dd><c:out value="${selected.class_name}"/></dd><dt>Dormitory</dt><dd><c:out value="${selected.dormitory_id}"/></dd></dl></c:if>
<c:if test="${canManageStudents}"><h3><c:choose><c:when test="${not empty selected}">Edit Student</c:when><c:otherwise>Add Student</c:otherwise></c:choose></h3>
<form method="post" action="${pageContext.request.contextPath}/students" class="management-form student-editor" id="student-editor">
<input type="hidden" name="csrfToken" value="<c:out value='${csrfToken}'/>">
<label>Student ID <input name="student_id" maxlength="16" pattern="[A-Za-z0-9_\-]{1,16}" value="<c:out value='${selected.student_id}'/>" required ${not empty selected ? 'readonly' : ''}></label>
<c:forEach var="f" items="${fields}"><label><c:out value="${f.label}"/><c:choose><c:when test="${f.inputType eq 'date'}"><input type="date" name="${f.name}" value="<c:out value='${selected[f.name]}'/>" ${f.required ? 'required' : ''}></c:when><c:otherwise><input type="${f.inputType}" name="${f.name}" maxlength="${f.length}" value="<c:out value='${selected[f.name]}'/>" ${f.required ? 'required' : ''}></c:otherwise></c:choose></label></c:forEach>
<label>Class (college and major are derived automatically)<select name="class_id" required><option value="">Select a class</option><c:forEach var="cl" items="${classes}"><option value="<c:out value='${cl.class_id}'/>" ${selected.class_id eq cl.class_id ? 'selected' : ''}><c:out value="${cl.class_id}"/> - <c:out value="${cl.class_name}"/> / <c:out value="${cl.major_name}"/> / <c:out value="${cl.college_name}"/></option></c:forEach></select></label>
<label>Dormitory<select name="dormitory_id"><option value="">Not assigned</option><c:forEach var="d" items="${dormitories}"><option value="<c:out value='${d.dormitory_id}'/>" ${selected.dormitory_id eq d.dormitory_id ? 'selected' : ''}><c:out value="${d.dormitory_id}"/> - <c:out value="${d.building_number}"/> / <c:out value="${d.room_number}"/></option></c:forEach></select></label>
<button name="action" value="${empty selected ? 'create' : 'update'}">${empty selected ? 'Add student' : 'Save changes'}</button> <a href="${pageContext.request.contextPath}/students">New / cancel</a>
</form></c:if>
</div></section></div><footer>Academic Administration</footer></main></body></html>
