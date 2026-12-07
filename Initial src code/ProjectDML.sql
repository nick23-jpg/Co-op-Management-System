USE coopmanagement;

-- =====================================================================
--  STUDENTS
-- =====================================================================

-- Query 1: View available co-op positions (approved, still open, deadline not passed).
SELECT
    p.PositionID,
    p.JobTitle,
    e.EmployerName,
    p.JobType,
    p.Location,
    CONCAT(sem.Term, ' ', sem.Year) AS Semester,
    p.Salary,
    p.NumberOfOpenings,
    p.ApplicationDeadline
FROM Position p
JOIN Employer e   ON e.EmployerID  = p.EmployerID
JOIN Semester sem ON sem.SemesterID = p.SemesterOffered
WHERE p.ApprovalStatus = 'Approved'
  AND p.Status = 'Open'
  AND (p.ApplicationDeadline IS NULL OR p.ApplicationDeadline >= CURDATE())
ORDER BY p.ApplicationDeadline;


-- Query 2: Search and filter positions by employer, location, semester and job type.
--          Any filter can be removed (or set to NULL in an application) to widen the search.
SELECT
    p.PositionID,
    p.JobTitle,
    e.EmployerName,
    p.JobType,
    p.Location,
    CONCAT(sem.Term, ' ', sem.Year) AS Semester,
    p.Salary,
    p.ApplicationDeadline
FROM Position p
JOIN Employer e   ON e.EmployerID  = p.EmployerID
JOIN Semester sem ON sem.SemesterID = p.SemesterOffered
WHERE p.ApprovalStatus = 'Approved'
  AND p.Status = 'Open'
  AND e.EmployerName LIKE '%TechNova%'          -- by employer
  AND p.Location     LIKE '%St. John%'          -- by location
  AND sem.Term = 'Winter' AND sem.Year = 2027   -- by semester
  AND p.JobType = 'Full-Time';                  -- by job type


-- Query 3: Submit an application (student 6 applies to position 13).
INSERT INTO Application (StudentID, PositionID, ApplicationDate, ApplicationStatus, InterviewStatus)
VALUES (6, 13, CURDATE(), 'Submitted', 'Not Scheduled');


-- Query 4: Track application and interview status for a student.
SELECT
    a.ApplicationID,
    p.JobTitle,
    e.EmployerName,
    CONCAT(sem.Term, ' ', sem.Year) AS Semester,
    a.ApplicationDate,
    a.ApplicationStatus,
    a.InterviewStatus
FROM Application a
JOIN Position p   ON p.PositionID  = a.PositionID
JOIN Employer e   ON e.EmployerID  = p.EmployerID
JOIN Semester sem ON sem.SemesterID = p.SemesterOffered
WHERE a.StudentID = 1
ORDER BY a.ApplicationDate DESC;


-- Query 5: View a student's current and past work-term records.
SELECT
    w.WorkTermID,
    CONCAT(sem.Term, ' ', sem.Year) AS Semester,
    e.EmployerName,
    p.JobTitle,
    w.StartDate,
    w.EndDate,
    CASE
        WHEN CURDATE() BETWEEN w.StartDate AND w.EndDate THEN 'Current'
        WHEN w.EndDate < CURDATE()                      THEN 'Past'
        ELSE 'Upcoming'
    END AS TermPeriod,
    w.EvaluationStatus,
    w.CompletionStatus
FROM WorkTerm w
JOIN Position p   ON p.PositionID  = w.PositionID
JOIN Employer e   ON e.EmployerID  = p.EmployerID
JOIN Semester sem ON sem.SemesterID = p.SemesterOffered
WHERE w.StudentID = 1
ORDER BY w.StartDate DESC;


-- =====================================================================
--  EMPLOYERS
-- =====================================================================

-- Query 6: Create an organization profile.
INSERT INTO Employer (EmployerName, IndustrySector, ContactPerson, ContactEmail, ContactPhone, EmployerStatus)
VALUES ('Avalon Health Analytics', 'Healthcare Technology', 'Priya Nair', 'pnair@avalonhealth.ca', '7095550199', 'Active');


-- Query 7: Update an organization profile.
UPDATE Employer
SET
    EmployerName   = 'TechNova Solutions Inc.',
    ContactPerson  = 'James Wilson',
    ContactEmail   = 'james.wilson@technova.com',
    ContactPhone   = '7094832633',
    IndustrySector = 'Information Technology'
WHERE EmployerID = 1;


-- Query 8: Submit a new position advertisement (goes in as Pending until a coordinator approves it).
INSERT INTO Position
    (EmployerID, SemesterOffered, JobTitle, JobDescription, JobType, Location, Salary, NumberOfOpenings, ApplicationDeadline, ApprovalStatus, Status)
VALUES
    (1, 5, 'Junior Software Developer', 'Assist with software development and testing.', 'Hybrid', 'St. John''s, NL', 19.75, 1, '2026-12-15', 'Pending', 'Open');


-- Query 9: Review applicants for one of the employer's positions.
SELECT
    a.ApplicationID,
    s.StudentID,
    s.FirstName,
    s.LastName,
    s.Email,
    pr.ProgramName,
    s.YearOfStudy,
    s.GPA,
    a.ApplicationDate,
    a.ApplicationStatus,
    a.InterviewStatus
FROM Application a
JOIN Student s  ON s.StudentID  = a.StudentID
JOIN Program pr ON pr.ProgramID = s.ProgramID
WHERE a.PositionID = 9
ORDER BY a.ApplicationDate;


-- Query 10: Record an interview outcome (successful interview -> offer made).
UPDATE Application
SET InterviewStatus   = 'Completed - Successful',
    ApplicationStatus = 'Offered'
WHERE ApplicationID = 10;

-- Query 10b: Record an unsuccessful interview.
UPDATE Application
SET InterviewStatus   = 'Completed - Unsuccessful',
    ApplicationStatus = 'Rejected'
WHERE ApplicationID = 15;


-- Query 11: Identify successful hires for an employer.
--           (Student accepts the offer; the trigger marks the position Filled when all openings are taken.)
UPDATE Application
SET ApplicationStatus = 'Accepted'
WHERE ApplicationID = 10;

SELECT
    e.EmployerName,
    p.PositionID,
    p.JobTitle,
    CONCAT(sem.Term, ' ', sem.Year) AS Semester,
    s.StudentID,
    CONCAT(s.FirstName, ' ', s.LastName) AS StudentName,
    s.Email,
    a.ApplicationDate,
    p.Status AS PositionStatus
FROM Application a
JOIN Student s    ON s.StudentID   = a.StudentID
JOIN Position p   ON p.PositionID  = a.PositionID
JOIN Employer e   ON e.EmployerID  = p.EmployerID
JOIN Semester sem ON sem.SemesterID = p.SemesterOffered
WHERE a.ApplicationStatus = 'Accepted'
  AND e.EmployerID = 1
ORDER BY sem.StartDate DESC;


-- =====================================================================
--  CO-OP COORDINATORS
-- =====================================================================

-- Query 12: Approve a pending position posting.
UPDATE Position
SET ApprovalStatus = 'Approved',
    CoordinatorID = 1,
    ApprovalDate = CURDATE()
WHERE PositionID = 11
  AND ApprovalStatus = 'Pending';

UPDATE Position
SET ApprovalDate = CURDATE(),
    Status = 'Closed'
WHERE PositionID = 10
  AND ApprovalStatus = 'Pending';

-- Query 13b: List postings still waiting for approval.
SELECT
    p.PositionID, e.EmployerName, p.JobTitle,
    CONCAT(sem.Term, ' ', sem.Year) AS Semester,
    p.ApplicationDeadline, p.ApprovalStatus
FROM Position p
JOIN Employer e   ON e.EmployerID  = p.EmployerID
JOIN Semester sem ON sem.SemesterID = p.SemesterOffered
WHERE p.ApprovalStatus = 'Pending'
ORDER BY p.ApplicationDeadline;


-- Query 14: Maintain employer records (deactivate an employer, then list all employer records).
UPDATE Employer
SET EmployerStatus = 'Suspended'
WHERE EmployerID = 6;

SELECT
    e.EmployerID, e.EmployerName, e.IndustrySector, e.ContactPerson,
    e.ContactEmail, e.ContactPhone, e.EmployerStatus,
    COUNT(p.PositionID) AS PositionsPosted
FROM Employer e
LEFT JOIN Position p ON p.EmployerID = e.EmployerID
GROUP BY e.EmployerID, e.EmployerName, e.IndustrySector, e.ContactPerson,
         e.ContactEmail, e.ContactPhone, e.EmployerStatus
ORDER BY e.EmployerName;


-- Query 15: Track each student's work-term requirement and completion.
SELECT
    s.StudentID,
    CONCAT(s.FirstName, ' ', s.LastName) AS StudentName,
    pr.ProgramName,
    pr.RequiredWorkTerms,
    COUNT(CASE WHEN w.CompletionStatus = 'Completed'   THEN 1 END) AS CompletedTerms,
    COUNT(CASE WHEN w.CompletionStatus = 'In Progress' THEN 1 END) AS InProgressTerms,
    COUNT(CASE WHEN w.CompletionStatus = 'Incomplete'  THEN 1 END) AS IncompleteTerms,
    pr.RequiredWorkTerms - COUNT(CASE WHEN w.CompletionStatus = 'Completed' THEN 1 END) AS TermsRemaining,
    s.WorkTermStatus
FROM Student s
JOIN Program pr     ON pr.ProgramID = s.ProgramID
LEFT JOIN WorkTerm w ON w.StudentID = s.StudentID
GROUP BY s.StudentID, StudentName, pr.ProgramName, pr.RequiredWorkTerms, s.WorkTermStatus
ORDER BY TermsRemaining DESC, s.LastName;


-- Query 16: Create a work-term record once a student has accepted an offer.
--           The trigger rejects this if the student has no accepted application
--           for the position, or already holds a work term overlapping these dates.
INSERT INTO WorkTerm (StudentID, PositionID, StartDate, EndDate, EvaluationStatus, CompletionStatus)
VALUES (1, 9, '2027-01-04', '2027-04-23', 'Pending', 'Not Started');

-- Query 16b: Example of a CONFLICTING work term - this statement fails on purpose.
--            Moving student 1's Winter 2027 term to start in August overlaps their
--            Spring 2026 term (2026-05-04 to 2026-08-21).
-- UPDATE WorkTerm SET StartDate = '2026-08-01' WHERE StudentID = 1 AND PositionID = 9;
-- -> ERROR 1644 (45000): Work term rejected: student already has a work term that overlaps these dates.
--
--            Inserting a work term without an accepted application also fails:
-- INSERT INTO WorkTerm (StudentID, PositionID, StartDate, EndDate) VALUES (6, 9, '2027-01-04', '2027-04-23');
-- -> ERROR 1644 (45000): Work term rejected: student has no accepted application for this position.


-- Query 17: Record work-term completion and evaluation.
UPDATE WorkTerm
SET CompletionStatus = 'Completed',
    EvaluationStatus = 'Satisfactory'
WHERE WorkTermID = 6;


-- Query 18: Monitor placement statistics per semester.
SELECT
    CONCAT(sem.Term, ' ', sem.Year)                         AS Semester,
    COUNT(DISTINCT a.StudentID)                              AS StudentsApplied,
    COUNT(DISTINCT CASE WHEN a.ApplicationStatus = 'Accepted' THEN a.StudentID END) AS StudentsPlaced,
    ROUND(COUNT(DISTINCT CASE WHEN a.ApplicationStatus = 'Accepted' THEN a.StudentID END) * 100.0
          / NULLIF(COUNT(DISTINCT a.StudentID), 0), 2)      AS PlacementRatePct
FROM Semester sem
LEFT JOIN Position p    ON p.SemesterOffered = sem.SemesterID
LEFT JOIN Application a ON a.PositionID = p.PositionID
GROUP BY sem.SemesterID, Semester
ORDER BY sem.StartDate;


-- Query 19: Hiring and application report - applications per position broken down by status.
SELECT
    CONCAT(sem.Term, ' ', sem.Year) AS Semester,
    e.EmployerName,
    p.PositionID,
    p.JobTitle,
    p.NumberOfOpenings,
    COUNT(a.ApplicationID)                                                              AS TotalApplications,
    COUNT(CASE WHEN a.ApplicationStatus IN ('Submitted','Under Review') THEN 1 END)     AS Pending,
    COUNT(CASE WHEN a.ApplicationStatus = 'Shortlisted'                 THEN 1 END)     AS Shortlisted,
    COUNT(CASE WHEN a.InterviewStatus LIKE 'Completed%'                 THEN 1 END)     AS Interviewed,
    COUNT(CASE WHEN a.ApplicationStatus = 'Offered'                     THEN 1 END)     AS Offered,
    COUNT(CASE WHEN a.ApplicationStatus = 'Accepted'                    THEN 1 END)     AS Hired,
    COUNT(CASE WHEN a.ApplicationStatus IN ('Rejected','Withdrawn')     THEN 1 END)     AS RejectedOrWithdrawn,
    p.Status                                                                            AS PositionStatus
FROM Position p
JOIN Employer e         ON e.EmployerID  = p.EmployerID
JOIN Semester sem       ON sem.SemesterID = p.SemesterOffered
LEFT JOIN Application a ON a.PositionID  = p.PositionID
WHERE p.ApprovalStatus = 'Approved'
GROUP BY sem.SemesterID, Semester, e.EmployerName, p.PositionID, p.JobTitle, p.NumberOfOpenings, p.Status
ORDER BY sem.StartDate DESC, e.EmployerName;


-- Query 20: Semester co-op report (one row per semester).
SELECT
    CONCAT(sem.Term, ' ', sem.Year)                                  AS Semester,
    sem.StartDate,
    sem.EndDate,
    COUNT(DISTINCT p.PositionID)                                     AS PositionsPosted,
    COUNT(DISTINCT CASE WHEN p.ApprovalStatus = 'Approved' THEN p.PositionID END) AS PositionsApproved,
    COUNT(DISTINCT CASE WHEN p.Status = 'Filled'   THEN p.PositionID END)         AS PositionsFilled,
    COUNT(DISTINCT CASE WHEN p.Status = 'Closed'   THEN p.PositionID END)         AS PositionsVacant,
    COUNT(DISTINCT p.EmployerID)                                     AS EmployersParticipating,
    COUNT(DISTINCT a.ApplicationID)                                  AS ApplicationsReceived,
    COUNT(DISTINCT CASE WHEN a.ApplicationStatus = 'Accepted' THEN a.StudentID END) AS StudentsPlaced,
    COUNT(DISTINCT w.WorkTermID)                                     AS WorkTerms,
    COUNT(DISTINCT CASE WHEN w.CompletionStatus = 'Completed' THEN w.WorkTermID END) AS WorkTermsCompleted
FROM Semester sem
LEFT JOIN Position p    ON p.SemesterOffered = sem.SemesterID
LEFT JOIN Application a ON a.PositionID = p.PositionID
LEFT JOIN WorkTerm w    ON w.PositionID = p.PositionID
GROUP BY sem.SemesterID, Semester, sem.StartDate, sem.EndDate
ORDER BY sem.StartDate;

-- Query 21: Annual co-op report (all semesters in a year rolled up).
SELECT
    sem.Year,
    COUNT(DISTINCT sem.SemesterID)                                   AS SemestersRun,
    COUNT(DISTINCT p.PositionID)                                     AS PositionsPosted,
    COUNT(DISTINCT CASE WHEN p.Status = 'Filled' THEN p.PositionID END) AS PositionsFilled,
    COUNT(DISTINCT CASE WHEN p.Status = 'Closed' THEN p.PositionID END) AS PositionsVacant,
    COUNT(DISTINCT p.EmployerID)                                     AS EmployersParticipating,
    COUNT(DISTINCT a.ApplicationID)                                  AS ApplicationsReceived,
    COUNT(DISTINCT CASE WHEN a.ApplicationStatus = 'Accepted' THEN a.StudentID END) AS StudentsPlaced,
    COUNT(DISTINCT w.WorkTermID)                                     AS WorkTerms,
    COUNT(DISTINCT CASE WHEN w.CompletionStatus = 'Completed' THEN w.WorkTermID END) AS WorkTermsCompleted
FROM Semester sem
LEFT JOIN Position p    ON p.SemesterOffered = sem.SemesterID
LEFT JOIN Application a ON a.PositionID = p.PositionID
LEFT JOIN WorkTerm w    ON w.PositionID = p.PositionID
GROUP BY sem.Year
ORDER BY sem.Year;


-- =====================================================================
--  SYSTEM REPORTS
-- =====================================================================

-- Query 22: Employer participation report (shows employers active across multiple recruitment cycles).
SELECT
    e.EmployerID,
    e.EmployerName,
    e.EmployerStatus,
    COUNT(DISTINCT p.SemesterOffered)                                  AS SemestersParticipated,
    GROUP_CONCAT(DISTINCT CONCAT(sem.Term, ' ', sem.Year) ORDER BY sem.StartDate SEPARATOR ', ') AS Semesters,
    COUNT(p.PositionID)                                                AS PositionsPosted,
    COUNT(CASE WHEN p.ApprovalStatus = 'Approved' THEN 1 END)          AS PositionsApproved,
    COUNT(CASE WHEN p.Status = 'Filled'           THEN 1 END)          AS PositionsFilled,
    (SELECT COUNT(*) FROM Application a
     JOIN Position p2 ON p2.PositionID = a.PositionID
     WHERE p2.EmployerID = e.EmployerID AND a.ApplicationStatus = 'Accepted') AS StudentsHired
FROM Employer e
LEFT JOIN Position p    ON p.EmployerID  = e.EmployerID
LEFT JOIN Semester sem  ON sem.SemesterID = p.SemesterOffered
GROUP BY e.EmployerID, e.EmployerName, e.EmployerStatus
ORDER BY PositionsPosted DESC, e.EmployerName;


-- Query 23: Student placement rate (overall).
SELECT
    (SELECT COUNT(*) FROM Student)                                   AS TotalStudents,
    (SELECT COUNT(DISTINCT StudentID) FROM Application)              AS StudentsApplied,
    (SELECT COUNT(DISTINCT StudentID) FROM Application
     WHERE ApplicationStatus = 'Accepted')                           AS StudentsPlaced,
    ROUND((SELECT COUNT(DISTINCT StudentID) FROM Application WHERE ApplicationStatus = 'Accepted') * 100.0
          / NULLIF((SELECT COUNT(*) FROM Student), 0), 2)            AS PlacementRatePct;


-- Query 24: Number of positions posted per semester.
SELECT
    CONCAT(sem.Term, ' ', sem.Year)              AS Semester,
    COUNT(p.PositionID)                          AS PositionsPosted,
    SUM(p.ApprovalStatus = 'Approved')           AS Approved,
    SUM(p.ApprovalStatus = 'Pending')            AS Pending,
    SUM(p.ApprovalStatus = 'Rejected')           AS Rejected,
    COALESCE(SUM(CASE WHEN p.ApprovalStatus = 'Approved' THEN p.NumberOfOpenings END), 0) AS OpeningsAvailable
FROM Semester sem
LEFT JOIN Position p ON p.SemesterOffered = sem.SemesterID
GROUP BY sem.SemesterID, Semester
ORDER BY sem.StartDate;


-- Query 25: Filled versus unfilled positions per semester (approved positions only).
SELECT
    CONCAT(sem.Term, ' ', sem.Year)   AS Semester,
    SUM(p.Status = 'Filled')          AS Filled,
    SUM(p.Status = 'Open')            AS StillOpen,
    SUM(p.Status = 'Closed')          AS ClosedUnfilled,
    SUM(p.Status <> 'Filled')         AS TotalUnfilled,
    ROUND(SUM(p.Status = 'Filled') * 100.0 / NULLIF(COUNT(p.PositionID), 0), 2) AS FillRatePct
FROM Semester sem
JOIN Position p ON p.SemesterOffered = sem.SemesterID
WHERE p.ApprovalStatus = 'Approved'
GROUP BY sem.SemesterID, Semester
ORDER BY sem.StartDate;


-- Query 26: Work-term completion rate per semester.
--           Rate = Completed / (Completed + Incomplete); terms still running are excluded.
SELECT
    CONCAT(sem.Term, ' ', sem.Year)            AS Semester,
    COUNT(w.WorkTermID)                        AS WorkTerms,
    SUM(w.CompletionStatus = 'Completed')      AS Completed,
    SUM(w.CompletionStatus = 'In Progress')    AS InProgress,
    SUM(w.CompletionStatus = 'Not Started')    AS NotStarted,
    SUM(w.CompletionStatus = 'Incomplete')     AS Incomplete,
    ROUND(SUM(w.CompletionStatus = 'Completed') * 100.0
          / NULLIF(SUM(w.CompletionStatus IN ('Completed','Incomplete')), 0), 2) AS CompletionRatePct
FROM WorkTerm w
JOIN Position p   ON p.PositionID  = w.PositionID
JOIN Semester sem ON sem.SemesterID = p.SemesterOffered
GROUP BY sem.SemesterID, Semester
ORDER BY sem.StartDate;

-- Query 26b: Overall work-term completion rate.
SELECT
    COUNT(*)                                   AS WorkTerms,
    SUM(CompletionStatus = 'Completed')        AS Completed,
    SUM(CompletionStatus = 'Incomplete')       AS Incomplete,
    ROUND(SUM(CompletionStatus = 'Completed') * 100.0
          / NULLIF(SUM(CompletionStatus IN ('Completed','Incomplete')), 0), 2) AS CompletionRatePct
FROM WorkTerm;


-- Query 27: Students who have not yet met their program's work-term requirement.
SELECT
    s.StudentID,
    CONCAT(s.FirstName, ' ', s.LastName) AS StudentName,
    pr.ProgramName,
    pr.RequiredWorkTerms,
    COUNT(CASE WHEN w.CompletionStatus = 'Completed' THEN 1 END) AS CompletedTerms,
    s.WorkTermStatus
FROM Student s
JOIN Program pr      ON pr.ProgramID = s.ProgramID
LEFT JOIN WorkTerm w ON w.StudentID = s.StudentID
GROUP BY s.StudentID, StudentName, pr.ProgramName, pr.RequiredWorkTerms, s.WorkTermStatus
HAVING CompletedTerms < pr.RequiredWorkTerms
ORDER BY s.LastName;


-- Query 28: Audit check for conflicting work terms (should always return zero rows thanks to the triggers).
SELECT
    w1.StudentID,
    w1.WorkTermID AS WorkTermA, w1.StartDate AS StartA, w1.EndDate AS EndA,
    w2.WorkTermID AS WorkTermB, w2.StartDate AS StartB, w2.EndDate AS EndB
FROM WorkTerm w1
JOIN WorkTerm w2
  ON w2.StudentID = w1.StudentID
 AND w2.WorkTermID > w1.WorkTermID
 AND w1.StartDate <= w2.EndDate
 AND w1.EndDate   >= w2.StartDate;


-- Query 29: Historical records for a previous semester (all positions, hires and work terms for Fall 2025).
SELECT
    CONCAT(sem.Term, ' ', sem.Year) AS Semester,
    e.EmployerName,
    p.JobTitle,
    p.Status AS PositionStatus,
    CONCAT(s.FirstName, ' ', s.LastName) AS StudentPlaced,
    w.StartDate,
    w.EndDate,
    w.EvaluationStatus,
    w.CompletionStatus
FROM Semester sem
JOIN Position p       ON p.SemesterOffered = sem.SemesterID
JOIN Employer e       ON e.EmployerID = p.EmployerID
LEFT JOIN WorkTerm w  ON w.PositionID = p.PositionID
LEFT JOIN Student s   ON s.StudentID = w.StudentID
WHERE sem.Term = 'Fall' AND sem.Year = 2025
ORDER BY e.EmployerName;