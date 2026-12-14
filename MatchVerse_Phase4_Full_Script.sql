-- MatchVerse DBMS Project (Phase 4) - MySQL 8.0
-- Student: Ayush Thakur | Roll No: 2510992555 | Course: 24CSE0209
-- Run this file on a FRESH database. Part 1 sets up and creates all programs;
-- Part 2 runs the executions in the order that gives the outputs shown in the report.
-- Take a screenshot of each execution and its output.

-- ================= PART 1: SETUP AND PROGRAMS =================

-- ---- Tables ----
CREATE DATABASE IF NOT EXISTS matchverse;
USE matchverse;

CREATE TABLE Location (
    Location_ID INT AUTO_INCREMENT PRIMARY KEY,
    City        VARCHAR(50) NOT NULL,
    State       VARCHAR(50) NOT NULL,
    Country     VARCHAR(50) NOT NULL
);

CREATE TABLE Users (
    User_ID        INT AUTO_INCREMENT PRIMARY KEY,
    Name           VARCHAR(100) NOT NULL,
    Age            INT NOT NULL CHECK (Age BETWEEN 18 AND 100),
    Gender         ENUM('Male','Female','Other') NOT NULL,
    Location_ID    INT NULL,
    Email          VARCHAR(100) NOT NULL UNIQUE,
    Profile_Status ENUM('Active','Inactive','Suspended') NOT NULL DEFAULT 'Active',
    FOREIGN KEY (Location_ID) REFERENCES Location(Location_ID)
);

CREATE TABLE Profile (
    Profile_ID           INT AUTO_INCREMENT PRIMARY KEY,
    User_ID              INT NOT NULL UNIQUE,
    Bio                  VARCHAR(255),
    Profile_Created_Date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Profile_Updated_Date DATETIME NULL,
    FOREIGN KEY (User_ID) REFERENCES Users(User_ID) ON DELETE CASCADE
);

CREATE TABLE Preference (
    Preference_ID      INT AUTO_INCREMENT PRIMARY KEY,
    User_ID            INT NOT NULL UNIQUE,
    Preferred_Gender   ENUM('Male','Female','Other','Any') NOT NULL,
    Min_Age            INT NOT NULL CHECK (Min_Age >= 18),
    Max_Age            INT NOT NULL,
    Preferred_Location VARCHAR(100) NULL,
    CHECK (Min_Age <= Max_Age),
    FOREIGN KEY (User_ID) REFERENCES Users(User_ID) ON DELETE CASCADE
);

CREATE TABLE Interest (
    Interest_ID   INT AUTO_INCREMENT PRIMARY KEY,
    Interest_Name VARCHAR(50) NOT NULL UNIQUE
);

CREATE TABLE User_Interest (
    User_Interest_ID INT AUTO_INCREMENT PRIMARY KEY,
    User_ID          INT NOT NULL,
    Interest_ID      INT NOT NULL,
    UNIQUE (User_ID, Interest_ID),
    FOREIGN KEY (User_ID) REFERENCES Users(User_ID) ON DELETE CASCADE,
    FOREIGN KEY (Interest_ID) REFERENCES Interest(Interest_ID)
);

CREATE TABLE Matches (
    Match_ID            INT AUTO_INCREMENT PRIMARY KEY,
    User1_ID            INT NOT NULL,
    User2_ID            INT NOT NULL,
    Match_Date          DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Match_Status        ENUM('Pending','Accepted','Rejected','Unmatched') NOT NULL DEFAULT 'Pending',
    Compatibility_Score DECIMAL(5,2) NULL CHECK (Compatibility_Score BETWEEN 0 AND 100),
    CHECK (User1_ID <> User2_ID),
    FOREIGN KEY (User1_ID) REFERENCES Users(User_ID),
    FOREIGN KEY (User2_ID) REFERENCES Users(User_ID)
);

CREATE TABLE Match_Preference (
    Match_Preference_ID INT AUTO_INCREMENT PRIMARY KEY,
    Match_ID            INT NOT NULL,
    Preference_Type     VARCHAR(50) NOT NULL,
    Preference_Value    VARCHAR(100) NOT NULL,
    FOREIGN KEY (Match_ID) REFERENCES Matches(Match_ID) ON DELETE CASCADE
);

CREATE TABLE Match_Interest (
    Match_Interest_ID INT AUTO_INCREMENT PRIMARY KEY,
    Match_ID          INT NOT NULL,
    Interest_ID       INT NOT NULL,
    UNIQUE (Match_ID, Interest_ID),
    FOREIGN KEY (Match_ID) REFERENCES Matches(Match_ID) ON DELETE CASCADE,
    FOREIGN KEY (Interest_ID) REFERENCES Interest(Interest_ID)
);

-- Support tables used by the stored programs
CREATE TABLE Match_Audit (
    Audit_ID   INT AUTO_INCREMENT PRIMARY KEY,
    Match_ID   INT NOT NULL,
    Old_Status VARCHAR(20),
    New_Status VARCHAR(20),
    Changed_On TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE User_Match_Summary (
    User_ID          INT PRIMARY KEY,
    Total_Matches    INT NOT NULL DEFAULT 0,
    Accepted_Matches INT NOT NULL DEFAULT 0,
    Avg_Score        DECIMAL(5,2) NOT NULL DEFAULT 0,
    Last_Updated     TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    FOREIGN KEY (User_ID) REFERENCES Users(User_ID) ON DELETE CASCADE
);

-- ---- Sample data ----
INSERT INTO Location (City, State, Country) VALUES
('Chandigarh','Chandigarh','India'),
('Patiala','Punjab','India'),
('Delhi','Delhi','India');

INSERT INTO Users (Name, Age, Gender, Location_ID, Email) VALUES
('Aarav Sharma',25,'Male',1,'aarav@mail.com'),
('Simran Kaur',23,'Female',1,'simran@mail.com'),
('Riya Verma',24,'Female',2,'riya@mail.com'),
('Kabir Singh',27,'Male',3,'kabir@mail.com'),
('Meera Nair',26,'Female',1,'meera@mail.com'),
('Rohan Gupta',29,'Male',2,'rohan@mail.com');

INSERT INTO Preference (User_ID, Preferred_Gender, Min_Age, Max_Age, Preferred_Location) VALUES
(1,'Female',21,27,'Chandigarh'),
(2,'Male',24,30,NULL),
(3,'Male',25,30,NULL),
(4,'Female',22,28,NULL),
(5,'Male',25,32,NULL),
(6,'Female',22,27,'Patiala');

INSERT INTO Interest (Interest_Name) VALUES
('Music'),('Travel'),('Cooking'),('Fitness'),('Movies'),('Reading');

INSERT INTO User_Interest (User_ID, Interest_ID) VALUES
(1,1),(1,2),(1,4),(2,1),(2,2),(2,5),(3,1),(3,3),(3,6),
(4,4),(4,5),(5,2),(5,5),(5,6),(6,1),(6,3);

-- ---- Function 1 ----
DELIMITER $$
CREATE FUNCTION fn_is_preference_compatible(p_seeker INT, p_candidate INT)
RETURNS TINYINT
READS SQL DATA
BEGIN
    DECLARE v_pref_gender VARCHAR(10);
    DECLARE v_min_age INT;
    DECLARE v_max_age INT;
    DECLARE v_pref_loc VARCHAR(100);
    DECLARE v_gender VARCHAR(10);
    DECLARE v_age INT;
    DECLARE v_city VARCHAR(50);
    DECLARE EXIT HANDLER FOR NOT FOUND RETURN 0;      -- no preference row or no such user
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN -1;  -- any other error

    IF p_seeker IS NULL OR p_candidate IS NULL THEN
        RETURN 0;
    END IF;

    SELECT Preferred_Gender, Min_Age, Max_Age, Preferred_Location
      INTO v_pref_gender, v_min_age, v_max_age, v_pref_loc
      FROM Preference WHERE User_ID = p_seeker;

    SELECT u.Gender, u.Age, l.City
      INTO v_gender, v_age, v_city
      FROM Users u LEFT JOIN Location l ON u.Location_ID = l.Location_ID
     WHERE u.User_ID = p_candidate;

    IF (v_pref_gender = 'Any' OR v_pref_gender = v_gender)
       AND v_age BETWEEN v_min_age AND v_max_age
       AND (v_pref_loc IS NULL OR v_pref_loc = v_city) THEN
        RETURN 1;
    END IF;
    RETURN 0;
END$$
DELIMITER ;

-- ---- Function 2 ----
DELIMITER $$
CREATE FUNCTION fn_calculate_compatibility(p_user1 INT, p_user2 INT)
RETURNS DECIMAL(5,2)
READS SQL DATA
BEGIN
    DECLARE v_shared INT DEFAULT 0;
    DECLARE v_p12 TINYINT;
    DECLARE v_p21 TINYINT;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION RETURN NULL;  -- NULL means invalid input or error

    IF p_user1 IS NULL OR p_user2 IS NULL OR p_user1 = p_user2 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Two different users are required';
    END IF;

    SELECT COUNT(*) INTO v_shared
      FROM User_Interest a
      JOIN User_Interest b ON a.Interest_ID = b.Interest_ID
     WHERE a.User_ID = p_user1 AND b.User_ID = p_user2;

    SET v_p12 = fn_is_preference_compatible(p_user1, p_user2);
    SET v_p21 = fn_is_preference_compatible(p_user2, p_user1);

    IF v_p12 < 0 OR v_p21 < 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Preference check failed';
    END IF;

    RETURN LEAST(v_shared * 15, 60) + 20 * v_p12 + 20 * v_p21;
END$$
DELIMITER ;

-- ---- Procedure 1 ----
DELIMITER $$
CREATE PROCEDURE sp_create_match(
    IN  p_user1    INT,
    IN  p_user2    INT,
    OUT p_match_id INT,
    OUT p_message  VARCHAR(255))
BEGIN
    DECLARE v_active INT DEFAULT 0;
    DECLARE v_score DECIMAL(5,2);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 p_message = MESSAGE_TEXT;
        ROLLBACK;
        SET p_match_id = NULL;
    END;

    SET p_match_id = NULL;
    SET p_message = NULL;

    SELECT COUNT(*) INTO v_active FROM Users
     WHERE User_ID IN (p_user1, p_user2) AND Profile_Status = 'Active';

    IF p_user1 = p_user2 OR v_active < 2 THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Both users must be different, existing and Active';
    END IF;

    START TRANSACTION;
    SET v_score = fn_calculate_compatibility(p_user1, p_user2);

    INSERT INTO Matches (User1_ID, User2_ID, Match_Status, Compatibility_Score)
    VALUES (p_user1, p_user2, 'Pending', v_score);
    SET p_match_id = LAST_INSERT_ID();

    INSERT INTO Match_Interest (Match_ID, Interest_ID)
    SELECT DISTINCT p_match_id, a.Interest_ID
      FROM User_Interest a
      JOIN User_Interest b ON a.Interest_ID = b.Interest_ID
     WHERE a.User_ID = p_user1 AND b.User_ID = p_user2;

    COMMIT;
    SET p_message = 'Match created successfully';
END$$
DELIMITER ;

-- ---- Procedure 2 ----
DELIMITER $$
CREATE PROCEDURE sp_update_match_status(
    IN  p_match_id   INT,
    IN  p_new_status VARCHAR(20),
    OUT p_message    VARCHAR(255))
BEGIN
    DECLARE v_old VARCHAR(20);
    DECLARE EXIT HANDLER FOR NOT FOUND
    BEGIN
        ROLLBACK;
        SET p_message = 'Match not found';
    END;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        GET DIAGNOSTICS CONDITION 1 p_message = MESSAGE_TEXT;
        ROLLBACK;
    END;

    IF p_new_status IS NULL OR
       p_new_status NOT IN ('Pending','Accepted','Rejected','Unmatched') THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Invalid status. Use Pending, Accepted, Rejected or Unmatched';
    END IF;

    START TRANSACTION;
    SELECT Match_Status INTO v_old FROM Matches
     WHERE Match_ID = p_match_id FOR UPDATE;

    IF v_old = p_new_status THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Match already has this status';
    END IF;

    UPDATE Matches SET Match_Status = p_new_status WHERE Match_ID = p_match_id;
    COMMIT;
    SET p_message = CONCAT('Match status updated from ', v_old, ' to ', p_new_status);
END$$
DELIMITER ;

-- ---- Cursor program 1 ----
DELIMITER $$
CREATE PROCEDURE sp_calculate_pending_scores(OUT p_updated INT)
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_match_id INT;
    DECLARE v_u1 INT;
    DECLARE v_u2 INT;
    DECLARE v_score DECIMAL(5,2);
    DECLARE cur_pending CURSOR FOR
        SELECT Match_ID, User1_ID, User2_ID
          FROM Matches
         WHERE Match_Status = 'Pending' AND Compatibility_Score IS NULL;
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_updated = -1;
    END;

    SET p_updated = 0;
    START TRANSACTION;
    OPEN cur_pending;
    score_loop: LOOP
        FETCH cur_pending INTO v_match_id, v_u1, v_u2;
        IF v_done = 1 THEN
            LEAVE score_loop;
        END IF;
        SET v_score = fn_calculate_compatibility(v_u1, v_u2);
        IF v_score IS NULL THEN
            SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Score calculation failed';
        END IF;
        UPDATE Matches SET Compatibility_Score = v_score WHERE Match_ID = v_match_id;
        SET p_updated = p_updated + 1;
    END LOOP;
    CLOSE cur_pending;
    COMMIT;
END$$
DELIMITER ;

-- ---- Cursor program 2 ----
DELIMITER $$
CREATE PROCEDURE sp_generate_user_match_summary(OUT p_users_processed INT)
BEGIN
    DECLARE v_done INT DEFAULT 0;
    DECLARE v_user_id INT;
    DECLARE v_total INT;
    DECLARE v_accepted INT;
    DECLARE v_avg DECIMAL(5,2);
    DECLARE cur_users CURSOR FOR
        SELECT User_ID FROM Users WHERE Profile_Status = 'Active';
    DECLARE CONTINUE HANDLER FOR NOT FOUND SET v_done = 1;
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK;
        SET p_users_processed = -1;
    END;

    SET p_users_processed = 0;
    START TRANSACTION;
    OPEN cur_users;
    user_loop: LOOP
        FETCH cur_users INTO v_user_id;
        IF v_done = 1 THEN
            LEAVE user_loop;
        END IF;

        SELECT COUNT(*),
               COALESCE(SUM(Match_Status = 'Accepted'), 0),
               COALESCE(AVG(Compatibility_Score), 0)
          INTO v_total, v_accepted, v_avg
          FROM Matches
         WHERE User1_ID = v_user_id OR User2_ID = v_user_id;

        INSERT INTO User_Match_Summary (User_ID, Total_Matches, Accepted_Matches, Avg_Score)
        VALUES (v_user_id, v_total, v_accepted, v_avg)
        ON DUPLICATE KEY UPDATE Total_Matches = v_total,
                                Accepted_Matches = v_accepted,
                                Avg_Score = v_avg;
        SET p_users_processed = p_users_processed + 1;
    END LOOP;
    CLOSE cur_users;
    COMMIT;
END$$
DELIMITER ;

-- ---- Trigger 1 ----
DELIMITER $$
CREATE TRIGGER trg_matches_before_insert
BEFORE INSERT ON Matches
FOR EACH ROW
BEGIN
    IF NEW.User1_ID = NEW.User2_ID THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'A user cannot be matched with themselves';
    END IF;

    IF NEW.Match_Status IN ('Pending','Accepted') AND EXISTS (
        SELECT 1 FROM Matches
         WHERE Match_Status IN ('Pending','Accepted')
           AND ((User1_ID = NEW.User1_ID AND User2_ID = NEW.User2_ID)
             OR (User1_ID = NEW.User2_ID AND User2_ID = NEW.User1_ID))) THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'An active match already exists for this pair of users';
    END IF;
END$$
DELIMITER ;

-- ---- Trigger 2 ----
DELIMITER $$
CREATE TRIGGER trg_matches_after_update
AFTER UPDATE ON Matches
FOR EACH ROW
BEGIN
    IF OLD.Match_Status = 'Unmatched' AND NEW.Match_Status <> 'Unmatched' THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Unmatched matches cannot be reopened';
    END IF;

    IF OLD.Match_Status <> NEW.Match_Status THEN
        INSERT INTO Match_Audit (Match_ID, Old_Status, New_Status)
        VALUES (NEW.Match_ID, OLD.Match_Status, NEW.Match_Status);
    END IF;
END$$
DELIMITER ;

-- ================= PART 2: EXECUTION (in this order) =================

-- ---- Cursor 1 ----
-- Matches added in bulk without scores
INSERT INTO Matches (User1_ID, User2_ID) VALUES (1,2),(4,5),(6,3);
CALL sp_calculate_pending_scores(@updated);
SELECT @updated AS rows_updated;
SELECT Match_ID, User1_ID, User2_ID, Compatibility_Score FROM Matches;

-- ---- Procedure 1 ----
CALL sp_create_match(1, 3, @mid, @msg);
SELECT @mid AS match_id, @msg AS message;

-- Same pair again (reversed): should be rejected
CALL sp_create_match(3, 1, @mid2, @msg2);
SELECT @mid2 AS match_id, @msg2 AS message;

-- ---- Function 1 ----
SELECT fn_is_preference_compatible(1,3) AS user1_accepts_user3,
       fn_is_preference_compatible(3,1) AS user3_accepts_user1;

-- ---- Function 2 ----
SELECT fn_calculate_compatibility(1,2) AS valid_pair,
       fn_calculate_compatibility(1,1) AS same_user;

-- ---- Procedure 2 ----
CALL sp_update_match_status(1, 'Accepted', @msg);  SELECT @msg AS message;
CALL sp_update_match_status(3, 'Unmatched', @msg); SELECT @msg AS message;
CALL sp_update_match_status(99, 'Accepted', @msg); SELECT @msg AS message;
CALL sp_update_match_status(2, 'Married', @msg);   SELECT @msg AS message;

-- ---- Trigger 1 (the two INSERTs are expected to fail) ----
INSERT INTO Matches (User1_ID, User2_ID) VALUES (2, 1);
INSERT INTO Matches (User1_ID, User2_ID) VALUES (1, 1);

-- ---- Trigger 2 (the UPDATE is expected to fail) ----
SELECT Audit_ID, Match_ID, Old_Status, New_Status FROM Match_Audit;
UPDATE Matches SET Match_Status = 'Pending' WHERE Match_ID = 3;

-- ---- Cursor 2 (run last) ----
CALL sp_generate_user_match_summary(@n);
SELECT @n AS users_processed;
SELECT User_ID, Total_Matches, Accepted_Matches, Avg_Score FROM User_Match_Summary;
