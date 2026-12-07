CREATE DATABASE coopmanagement;

USE coopmanagement;
SET SQL_MODE = "NO_AUTO_VALUE_ON_ZERO";
START TRANSACTION;
SET time_zone = "+00:00";
-- ---------------------------------------------------------------------
-- Program
-- ---------------------------------------------------------------------
CREATE TABLE Program (
  ProgramID          INT          NOT NULL AUTO_INCREMENT,
  ProgramName        VARCHAR(100) NOT NULL,
  RequiredWorkTerms  INT UNSIGNED NOT NULL DEFAULT 2,
  PRIMARY KEY (ProgramID),
  UNIQUE KEY uq_Program_Name (ProgramName)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- Coordinator
-- ---------------------------------------------------------------------
CREATE TABLE Coordinator (
  CoordinatorID    INT          NOT NULL AUTO_INCREMENT,
  CoordinatorName  VARCHAR(100) NOT NULL,
  OfficeLocation   VARCHAR(100) DEFAULT NULL,
  Phone            VARCHAR(20)  DEFAULT NULL,
  Email            VARCHAR(100) NOT NULL,
  PRIMARY KEY (CoordinatorID),
  UNIQUE KEY uq_Coordinator_Email (Email)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- Employer
-- ---------------------------------------------------------------------
CREATE TABLE Employer (
  EmployerID      INT          NOT NULL AUTO_INCREMENT,
  EmployerName    VARCHAR(100) NOT NULL,
  IndustrySector  VARCHAR(100) DEFAULT NULL,
  ContactPerson   VARCHAR(100) NOT NULL,
  ContactEmail    VARCHAR(100) NOT NULL,
  ContactPhone    VARCHAR(20)  DEFAULT NULL,
  EmployerStatus  ENUM('Active','Inactive','Suspended') NOT NULL DEFAULT 'Active',
  PRIMARY KEY (EmployerID),
  UNIQUE KEY uq_Employer_Email (ContactEmail)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- Semester  (one row per recruitment / work-term cycle)
-- ---------------------------------------------------------------------
CREATE TABLE Semester (
  SemesterID  INT  NOT NULL AUTO_INCREMENT,
  Term        ENUM('Winter','Spring','Fall') NOT NULL,
  Year        YEAR NOT NULL,
  StartDate   DATE NOT NULL,
  EndDate     DATE NOT NULL,
  PRIMARY KEY (SemesterID),
  UNIQUE KEY uq_Semester_TermYear (Term, Year),
  CONSTRAINT chk_Semester_Dates CHECK (EndDate > StartDate)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- Student
-- ---------------------------------------------------------------------
CREATE TABLE Student (
  StudentID       INT          NOT NULL AUTO_INCREMENT,
  ProgramID       INT          NOT NULL,
  FirstName       VARCHAR(50)  NOT NULL,
  LastName        VARCHAR(50)  NOT NULL,
  Email           VARCHAR(100) NOT NULL,
  Phone           VARCHAR(20)  DEFAULT NULL,
  YearOfStudy     TINYINT UNSIGNED DEFAULT NULL,
  GPA             DECIMAL(3,2) DEFAULT NULL,
  -- Maintained automatically by the WorkTerm triggers below
  WorkTermStatus  ENUM('Not Started','In Progress','Completed') NOT NULL DEFAULT 'Not Started',
  PRIMARY KEY (StudentID),
  UNIQUE KEY uq_Student_Email (Email),
  KEY idx_Student_Program (ProgramID),
  CONSTRAINT fk_Student_Program FOREIGN KEY (ProgramID) REFERENCES Program (ProgramID),
  CONSTRAINT chk_Student_GPA CHECK (GPA IS NULL OR GPA BETWEEN 0.00 AND 4.00)
) ENGINE=InnoDB;
-- ---------------------------------------------------------------------
-- Position  (a co-op job advertisement for one semester)
-- ---------------------------------------------------------------------
CREATE TABLE Position (
  PositionID           INT           NOT NULL AUTO_INCREMENT,
  EmployerID           INT           NOT NULL,
  SemesterOffered      INT           NOT NULL,           -- FK -> Semester
  CoordinatorID        INT           DEFAULT NULL,       -- approving coordinator (NULL until reviewed)
  JobTitle             VARCHAR(100)  NOT NULL,
  JobDescription       TEXT          DEFAULT NULL,
  JobType              ENUM('Full-Time','Part-Time','Remote','Hybrid') NOT NULL DEFAULT 'Full-Time',
  Location             VARCHAR(100)  DEFAULT NULL,
  Salary               DECIMAL(10,2) DEFAULT NULL,       -- hourly rate
  NumberOfOpenings     INT           NOT NULL DEFAULT 1,
  ApplicationDeadline  DATE          DEFAULT NULL,
  ApprovalStatus       ENUM('Pending','Approved','Rejected') NOT NULL DEFAULT 'Pending',
  ApprovalDate         DATE          DEFAULT NULL,
  -- Open   = still recruiting
  -- Filled = every opening has an accepted student (set by trigger)
  -- Closed = recruitment ended with at least one opening unfilled (vacant)
  Status               ENUM('Open','Filled','Closed') NOT NULL DEFAULT 'Open',
  PRIMARY KEY (PositionID),
  KEY idx_Position_Employer (EmployerID),
  KEY idx_Position_Semester (SemesterOffered),
  KEY idx_Position_Coordinator (CoordinatorID),
  CONSTRAINT fk_Position_Employer    FOREIGN KEY (EmployerID)      REFERENCES Employer (EmployerID),
  CONSTRAINT fk_Position_Semester    FOREIGN KEY (SemesterOffered) REFERENCES Semester (SemesterID),
  CONSTRAINT fk_Position_Coordinator FOREIGN KEY (CoordinatorID)   REFERENCES Coordinator (CoordinatorID),
  CONSTRAINT chk_Position_Openings   CHECK (NumberOfOpenings > 0),
  CONSTRAINT chk_Position_Salary     CHECK (Salary IS NULL OR Salary >= 0)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- Application  (a student applying to one position)
-- ---------------------------------------------------------------------
CREATE TABLE Application (
  ApplicationID      INT  NOT NULL AUTO_INCREMENT,
  StudentID          INT  NOT NULL,
  PositionID         INT  NOT NULL,
  ApplicationDate    DATE NOT NULL DEFAULT (CURDATE()),
  ApplicationStatus  ENUM('Submitted','Under Review','Shortlisted','Offered','Accepted','Rejected','Withdrawn')
                          NOT NULL DEFAULT 'Submitted',
  InterviewStatus    ENUM('Not Scheduled','Scheduled','Completed - Successful','Completed - Unsuccessful','Cancelled')
                          NOT NULL DEFAULT 'Not Scheduled',
  PRIMARY KEY (ApplicationID),
  UNIQUE KEY uq_Application_StudentPosition (StudentID, PositionID),   -- one application per student per position
  KEY idx_Application_Position (PositionID),
  CONSTRAINT fk_Application_Student  FOREIGN KEY (StudentID)  REFERENCES Student (StudentID),
  CONSTRAINT fk_Application_Position FOREIGN KEY (PositionID) REFERENCES Position (PositionID)
) ENGINE=InnoDB;

-- ---------------------------------------------------------------------
-- WorkTerm  (a student actually placed in a position)
-- ---------------------------------------------------------------------
CREATE TABLE WorkTerm (
  WorkTermID        INT  NOT NULL AUTO_INCREMENT,
  StudentID         INT  NOT NULL,
  PositionID        INT  NOT NULL,
  StartDate         DATE NOT NULL,
  EndDate           DATE NOT NULL,
  EvaluationStatus  ENUM('Pending','Satisfactory','Unsatisfactory') NOT NULL DEFAULT 'Pending',
  CompletionStatus  ENUM('Not Started','In Progress','Completed','Incomplete') NOT NULL DEFAULT 'Not Started',
  PRIMARY KEY (WorkTermID),
  UNIQUE KEY uq_WorkTerm_StudentPosition (StudentID, PositionID),
  KEY idx_WorkTerm_Position (PositionID),
  CONSTRAINT fk_WorkTerm_Student  FOREIGN KEY (StudentID)  REFERENCES Student (StudentID),
  CONSTRAINT fk_WorkTerm_Position FOREIGN KEY (PositionID) REFERENCES Position (PositionID),
  CONSTRAINT chk_WorkTerm_Dates   CHECK (EndDate > StartDate)
) ENGINE=InnoDB;

-- =====================================================================
--  TRIGGERS
-- =====================================================================
DELIMITER $$

-- ---------------------------------------------------------------------
-- Business rule: a student cannot hold two work terms whose dates
-- overlap, and a work term can only be created for a position the
-- student has an ACCEPTED application for.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_WorkTerm_BeforeInsert
BEFORE INSERT ON WorkTerm
FOR EACH ROW
BEGIN
  IF NOT EXISTS (
      SELECT 1 FROM Application
      WHERE StudentID = NEW.StudentID
        AND PositionID = NEW.PositionID
        AND ApplicationStatus = 'Accepted'
  ) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Work term rejected: student has no accepted application for this position.';
  END IF;
IF EXISTS (
      SELECT 1 FROM WorkTerm
      WHERE StudentID = NEW.StudentID
        AND NEW.StartDate <= EndDate
        AND NEW.EndDate   >= StartDate
  ) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Work term rejected: student already has a work term that overlaps these dates.';
  END IF;
END$$

CREATE TRIGGER trg_WorkTerm_BeforeUpdate
BEFORE UPDATE ON WorkTerm
FOR EACH ROW
BEGIN
  IF EXISTS (
      SELECT 1 FROM WorkTerm
      WHERE StudentID = NEW.StudentID
        AND WorkTermID <> NEW.WorkTermID
        AND NEW.StartDate <= EndDate
        AND NEW.EndDate   >= StartDate
  ) THEN
    SIGNAL SQLSTATE '45000'
      SET MESSAGE_TEXT = 'Work term rejected: student already has a work term that overlaps these dates.';
  END IF;
END$$

-- ---------------------------------------------------------------------
-- Keep Student.WorkTermStatus in sync with the student's work terms
-- and the number of work terms required by their program.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_WorkTerm_AfterInsert
AFTER INSERT ON WorkTerm
FOR EACH ROW
BEGIN
  UPDATE Student s
  JOIN Program p ON p.ProgramID = s.ProgramID
  SET s.WorkTermStatus = CASE
      WHEN (SELECT COUNT(*) FROM WorkTerm w
            WHERE w.StudentID = s.StudentID AND w.CompletionStatus = 'Completed') >= p.RequiredWorkTerms
        THEN 'Completed'
      ELSE 'In Progress'
  END
  WHERE s.StudentID = NEW.StudentID;
END$$

CREATE TRIGGER trg_WorkTerm_AfterUpdate
AFTER UPDATE ON WorkTerm
FOR EACH ROW
BEGIN
  UPDATE Student s
  JOIN Program p ON p.ProgramID = s.ProgramID
  SET s.WorkTermStatus = CASE
      WHEN (SELECT COUNT(*) FROM WorkTerm w
            WHERE w.StudentID = s.StudentID AND w.CompletionStatus = 'Completed') >= p.RequiredWorkTerms
        THEN 'Completed'
      ELSE 'In Progress'
  END
  WHERE s.StudentID = NEW.StudentID;
END$$

-- ---------------------------------------------------------------------
-- Mark a position Filled once accepted applications reach the number
-- of openings; re-open it if an acceptance is withdrawn.
-- ---------------------------------------------------------------------
CREATE TRIGGER trg_Application_AfterInsert
AFTER INSERT ON Application
FOR EACH ROW
BEGIN
  IF NEW.ApplicationStatus = 'Accepted' THEN
    UPDATE Position p
    SET p.Status = 'Filled'
    WHERE p.PositionID = NEW.PositionID
      AND (SELECT COUNT(*) FROM Application a
           WHERE a.PositionID = p.PositionID AND a.ApplicationStatus = 'Accepted') >= p.NumberOfOpenings;
  END IF;
END$$

CREATE TRIGGER trg_Application_AfterUpdate
AFTER UPDATE ON Application
FOR EACH ROW
BEGIN
  IF NEW.ApplicationStatus <> OLD.ApplicationStatus THEN
    UPDATE Position p
    SET p.Status = CASE
        WHEN (SELECT COUNT(*) FROM Application a
              WHERE a.PositionID = p.PositionID AND a.ApplicationStatus = 'Accepted') >= p.NumberOfOpenings
          THEN 'Filled'
        WHEN p.Status = 'Filled' THEN 'Open'
        ELSE p.Status
    END
    WHERE p.PositionID = NEW.PositionID;
  END IF;
END$$

DELIMITER ;
-- =====================================================================
--  SEED DATA
--  Covers five semesters (Fall 2025 - Winter 2027) so that historical
--  records, repeat employers, filled/vacant positions and work-term
--  completion can all be reported on.
-- =====================================================================

INSERT INTO Program (ProgramID, ProgramName, RequiredWorkTerms) VALUES
(1, 'Computing Systems',                  3),
(2, 'Business Administration',            2),
(3, 'Electrical Engineering Technology',  1);

INSERT INTO Coordinator (CoordinatorID, CoordinatorName, OfficeLocation, Phone, Email) VALUES
(1, 'Karen O''Neill', 'CP-204', '7097581234', 'koneill@college.ca'),
(2, 'Mark Pelley',    'CP-206', '7097585678', 'mpelley@college.ca');

INSERT INTO Employer (EmployerID, EmployerName, IndustrySector, ContactPerson, ContactEmail, ContactPhone, EmployerStatus) VALUES
(1, 'TechNova Solutions',     'Information Technology',     'James Wilson',  'james@technova.com',          '7094832633', 'Active'),
(2, 'Digital Edge Inc.',      'Software Development',       'Debbie Miller', 'debMiller@digitaledge.com',   '7095364636', 'Active'),
(3, 'Atlantic Systems',       'Technology',                 'Robert Taylor', 'robert@atlanticsystems.com',  '7093334455', 'Active'),
(4, 'Triware Technologies',   'Technology',                 'Sarah Butters', 'sarahB@triwaretech.com',      '7093545623', 'Active'),
(5, 'Harbour Logistics Ltd.', 'Transportation & Logistics', 'Paul Hynes',    'phynes@harbourlogistics.ca',  '7097221900', 'Active'),
(6, 'Northern Power Corp.',   'Energy',                     'Linda Chen',    'lchen@northernpower.ca',      '7099445050', 'Inactive');

INSERT INTO Semester (SemesterID, Term, Year, StartDate, EndDate) VALUES
(1, 'Fall',   2025, '2025-09-02', '2025-12-19'),
(2, 'Winter', 2026, '2026-01-05', '2026-04-24'),
(3, 'Spring', 2026, '2026-05-04', '2026-08-21'),
(4, 'Fall',   2026, '2026-09-01', '2026-12-18'),
(5, 'Winter', 2027, '2027-01-04', '2027-04-23');

INSERT INTO Student (StudentID, ProgramID, FirstName, LastName, Email, Phone, YearOfStudy, GPA) VALUES
(1, 1, 'John',   'Smith',    'john_smith@hotmail.com', '7095369886', 3, 3.45),
(2, 1, 'Mary',   'Johnson',  'maryJ@gmail.com',        '7094543345', 3, 3.80),
(3, 1, 'David',  'Brown',    'davidB@yahoo.com',       '7094374276', 2, 2.95),
(4, 2, 'Jane',   'Edwards',  'janeEddy@gmail.com',     '7096352874', 2, 3.60),
(5, 3, 'Ahmed',  'Khan',     'ahmed.khan@gmail.com',   '7098812233', 3, 3.10),
(6, 1, 'Sophie', 'Tremblay', 'sophie.t@outlook.com',   '7092217788', 1, 3.20);

INSERT INTO Position
(PositionID, EmployerID, SemesterOffered, CoordinatorID, JobTitle, JobDescription, JobType, Location, Salary, NumberOfOpenings, ApplicationDeadline, ApprovalStatus, ApprovalDate, Status) VALUES
-- Fall 2025 (historical)
(1,  1, 1, 1, 'Junior IT Support Technician',     'Front-line hardware and software support for office staff.',      'Full-Time', 'St. John''s, NL',    18.50, 1, '2025-07-15', 'Approved', '2025-06-20', 'Filled'),
(2,  2, 1, 1, 'Web Developer Intern',             'Assist with the client web development project.',                 'Hybrid',    'Corner Brook, NL',   19.00, 1, '2025-07-20', 'Approved', '2025-06-25', 'Filled'),
-- Winter 2026 (historical)
(3,  3, 2, 2, 'Help Desk Analyst',                'Tier 1 help desk and ticket triage.',                             'Full-Time', 'Paradise, NL',       17.75, 1, '2025-11-14', 'Approved', '2025-10-30', 'Filled'),
(4,  5, 2, 2, 'Operations Analyst Co-op',         'Analyse shipping schedules and build Excel dashboards.',          'Full-Time', 'Mount Pearl, NL',    20.00, 1, '2025-11-21', 'Approved', '2025-11-01', 'Closed'),
-- Spring 2026 (historical)
(5,  1, 3, 1, 'Systems Administrator Assistant',  'Support server patching, backups and user provisioning.',          'Full-Time', 'St. John''s, NL',    19.25, 1, '2026-03-13', 'Approved', '2026-02-27', 'Filled'),
(6,  6, 3, 1, 'Electrical Technologist Co-op',    'Assist with substation inspections and drawing updates.',          'Full-Time', 'Labrador City, NL',  24.00, 1, '2026-03-20', 'Approved', '2026-03-02', 'Filled'),
-- Fall 2026 (current work terms)
(7,  4, 4, 2, 'Software Developer Co-op',         'Develop features for an internal .NET application.',               'Hybrid',    'St. John''s, NL',    21.00, 1, '2026-07-17', 'Approved', '2026-06-30', 'Filled'),
(8,  2, 4, 2, 'QA Tester',                        'Write and execute test cases for web applications.',               'Remote',    'Remote',             18.00, 1, '2026-07-24', 'Approved', '2026-07-02', 'Closed'),
-- Winter 2027 (current recruitment cycle)
(9,  1, 5, 1, 'Junior IT Personnel',              'Assist the IT team with day-to-day operations.',                   'Full-Time', 'St. John''s, NL',    18.75, 1, '2026-11-20', 'Approved', '2026-10-15', 'Open'),
(10, 2, 5, NULL, 'Web Development Intern',        'Assist with the web development project.',                        'Hybrid',    'Corner Brook, NL',   19.50, 1, '2026-11-27', 'Pending',  NULL,         'Open'),
(11, 3, 5, NULL, 'IT Support Co-op',              'Assist the IT team with user support.',                           'Full-Time', 'Paradise, NL',       18.00, 2, '2026-12-05', 'Pending',  NULL,         'Open'),
(12, 4, 5, 2, 'Web Development Intern',           'Build and maintain client web portals.',                           'Remote',    'St. John''s, NL',    20.00, 1, '2026-11-15', 'Approved', '2026-10-20', 'Open'),
(13, 5, 5, 1, 'Business Analyst Co-op',           'Gather requirements and document logistics processes.',            'Part-Time', 'Mount Pearl, NL',    17.00, 1, '2026-11-30', 'Approved', '2026-10-22', 'Open'),
(14, 6, 5, 2, 'Field Technician Co-op',           'Field support for remote power installations.',                    'Full-Time', 'Labrador City, NL',  25.00, 1, '2026-10-30', 'Rejected', '2026-10-12', 'Closed');

INSERT INTO Application (ApplicationID, StudentID, PositionID, ApplicationDate, ApplicationStatus, InterviewStatus) VALUES
-- Fall 2025
(1,  1, 1,  '2025-07-10', 'Accepted',     'Completed - Successful'),
(2,  2, 2,  '2025-07-12', 'Accepted',     'Completed - Successful'),
(3,  3, 2,  '2025-07-14', 'Rejected',     'Completed - Unsuccessful'),
-- Winter 2026
(4,  3, 3,  '2025-11-05', 'Accepted',     'Completed - Successful'),
(5,  4, 4,  '2025-11-10', 'Withdrawn',    'Cancelled'),
-- Spring 2026
(6,  1, 5,  '2026-03-02', 'Accepted',     'Completed - Successful'),
(7,  5, 6,  '2026-03-05', 'Accepted',     'Completed - Successful'),
-- Fall 2026
(8,  2, 7,  '2026-07-06', 'Accepted',     'Completed - Successful'),
(9,  3, 8,  '2026-07-08', 'Rejected',     'Completed - Unsuccessful'),
-- Winter 2027 (in progress)
(10, 1, 9,  '2026-11-01', 'Shortlisted',  'Scheduled'),
(11, 6, 9,  '2026-11-03', 'Under Review', 'Not Scheduled'),
(12, 4, 12, '2026-10-28', 'Accepted',     'Completed - Successful'),   -- trigger marks position 12 Filled
(13, 3, 12, '2026-11-02', 'Rejected',     'Completed - Unsuccessful'),
(14, 3, 13, '2026-11-04', 'Submitted',    'Not Scheduled'),
(15, 5, 13, '2026-11-05', 'Under Review', 'Scheduled');

INSERT INTO WorkTerm (WorkTermID, StudentID, PositionID, StartDate, EndDate, EvaluationStatus, CompletionStatus) VALUES
(1, 1, 1,  '2025-09-02', '2025-12-19', 'Satisfactory',   'Completed'),
(2, 2, 2,  '2025-09-02', '2025-12-19', 'Satisfactory',   'Completed'),
(3, 3, 3,  '2026-01-05', '2026-04-24', 'Unsatisfactory', 'Incomplete'),
(4, 1, 5,  '2026-05-04', '2026-08-21', 'Satisfactory',   'Completed'),
(5, 5, 6,  '2026-05-04', '2026-08-21', 'Satisfactory',   'Completed'),
(6, 2, 7,  '2026-09-01', '2026-12-18', 'Pending',        'In Progress'),
(7, 4, 12, '2027-01-04', '2027-04-23', 'Pending',        'Not Started');