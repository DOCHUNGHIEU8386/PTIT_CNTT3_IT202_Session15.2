
-- MINI SOCIAL NETWORK - FULL PRACTICAL SQL FILE
-- Database Centric: Trigger, Transaction, Stored Procedure
-- ===============================================

DROP DATABASE IF EXISTS mini_social_network;
CREATE DATABASE mini_social_network
CHARACTER SET utf8mb4
COLLATE utf8mb4_unicode_ci;

USE mini_social_network;

-- ================= USERS =================
CREATE TABLE Users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    username VARCHAR(50) NOT NULL UNIQUE,
    password VARCHAR(255) NOT NULL,
    email VARCHAR(100) NOT NULL UNIQUE,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- ================= POSTS =================
CREATE TABLE Posts (
    post_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    like_count INT DEFAULT 0,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
);

-- ================= COMMENTS =================
CREATE TABLE Comments (
    comment_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT NOT NULL,
    user_id INT NOT NULL,
    content TEXT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    FOREIGN KEY (post_id) REFERENCES Posts(post_id) ON DELETE CASCADE,
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE
);

-- ================= LIKES =================
CREATE TABLE Likes (
    user_id INT NOT NULL,
    post_id INT NOT NULL,
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, post_id),
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (post_id) REFERENCES Posts(post_id) ON DELETE CASCADE
);

-- ================= FRIENDS =================
CREATE TABLE Friends (
    user_id INT NOT NULL,
    friend_id INT NOT NULL,
    status VARCHAR(20) DEFAULT 'pending',
    created_at DATETIME DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, friend_id),
    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (friend_id) REFERENCES Users(user_id) ON DELETE CASCADE,
    CHECK (status IN ('pending','accepted'))
);

-- ================= LOG TABLES =================
CREATE TABLE user_log (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    action VARCHAR(100),
    log_time DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE post_log (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    post_id INT,
    action VARCHAR(100),
    log_time DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE like_log (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    post_id INT,
    action VARCHAR(50),
    log_time DATETIME DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE friend_log (
    log_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    friend_id INT,
    action VARCHAR(100),
    log_time DATETIME DEFAULT CURRENT_TIMESTAMP
);

-- ================= STORED PROCEDURES =================
DELIMITER $$

CREATE PROCEDURE sp_register_user(
    IN p_username VARCHAR(50),
    IN p_password VARCHAR(255),
    IN p_email VARCHAR(100)
)
BEGIN
    IF EXISTS (SELECT 1 FROM Users WHERE username = p_username) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Username already exists';
    END IF;

    IF EXISTS (SELECT 1 FROM Users WHERE email = p_email) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Email already exists';
    END IF;

    INSERT INTO Users(username,password,email)
    VALUES (p_username,p_password,p_email);
END$$

CREATE PROCEDURE sp_create_post(
    IN p_user_id INT,
    IN p_content TEXT
)
BEGIN
    IF p_content IS NULL OR LENGTH(TRIM(p_content)) = 0 THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Content cannot be empty';
    END IF;

    INSERT INTO Posts(user_id,content)
    VALUES (p_user_id,p_content);
END$$

CREATE PROCEDURE sp_send_friend_request(
    IN p_sender INT,
    IN p_receiver INT
)
BEGIN
    IF p_sender = p_receiver THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Cannot friend yourself';
    END IF;

    IF EXISTS (
        SELECT 1 FROM Friends
        WHERE user_id = p_sender AND friend_id = p_receiver
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'Friend request already sent';
    END IF;

    INSERT INTO Friends(user_id, friend_id, status)
    VALUES (p_sender, p_receiver, 'pending');
END$$

CREATE PROCEDURE sp_remove_friend(
    IN p_user INT,
    IN p_friend INT
)
BEGIN
    START TRANSACTION;

    DELETE FROM Friends
    WHERE (user_id=p_user AND friend_id=p_friend)
       OR (user_id=p_friend AND friend_id=p_user);

    COMMIT;
END$$

CREATE PROCEDURE sp_delete_post(
    IN p_post_id INT,
    IN p_user_id INT
)
BEGIN
    START TRANSACTION;

    IF NOT EXISTS (
        SELECT 1 FROM Posts
        WHERE post_id=p_post_id AND user_id=p_user_id
    ) THEN
        SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'No permission to delete';
    END IF;

    DELETE FROM Posts WHERE post_id=p_post_id;

    COMMIT;
END$$

CREATE PROCEDURE sp_delete_user(IN p_user_id INT)
BEGIN
    START TRANSACTION;
    DELETE FROM Users WHERE user_id = p_user_id;
    COMMIT;
END$$

-- ================= TRIGGERS =================

CREATE TRIGGER trg_user_register
AFTER INSERT ON Users
FOR EACH ROW
BEGIN
    INSERT INTO user_log(user_id, action)
    VALUES (NEW.user_id, 'REGISTER');
END$$

CREATE TRIGGER trg_post_create
AFTER INSERT ON Posts
FOR EACH ROW
BEGIN
    INSERT INTO post_log(post_id, action)
    VALUES (NEW.post_id, 'CREATE_POST');
END$$

CREATE TRIGGER trg_like_insert
AFTER INSERT ON Likes
FOR EACH ROW
BEGIN
    UPDATE Posts SET like_count = like_count + 1
    WHERE post_id = NEW.post_id;

    INSERT INTO like_log(user_id, post_id, action)
    VALUES (NEW.user_id, NEW.post_id, 'LIKE');
END$$

CREATE TRIGGER trg_like_delete
AFTER DELETE ON Likes
FOR EACH ROW
BEGIN
    UPDATE Posts SET like_count = like_count - 1
    WHERE post_id = OLD.post_id;

    INSERT INTO like_log(user_id, post_id, action)
    VALUES (OLD.user_id, OLD.post_id, 'UNLIKE');
END$$

CREATE TRIGGER trg_friend_request
AFTER INSERT ON Friends
FOR EACH ROW
BEGIN
    INSERT INTO friend_log(user_id, friend_id, action)
    VALUES (NEW.user_id, NEW.friend_id, 'SEND_REQUEST');
END$$

CREATE TRIGGER trg_accept_friend
AFTER UPDATE ON Friends
FOR EACH ROW
BEGIN
    IF OLD.status = 'pending' AND NEW.status = 'accepted' THEN
        INSERT IGNORE INTO Friends(user_id, friend_id, status)
        VALUES (NEW.friend_id, NEW.user_id, 'accepted');
    END IF;
END$$

DELIMITER ;

-- ================= DEMO DATA =================
CALL sp_register_user('alice','123','alice@gmail.com');
CALL sp_register_user('bob','123','bob@gmail.com');
CALL sp_register_user('charlie','123','charlie@gmail.com');

CALL sp_create_post(1,'Hello World');
CALL sp_create_post(2,'My first post');

INSERT INTO Likes VALUES (1,1,NOW());
INSERT INTO Likes VALUES (2,1,NOW());

CALL sp_send_friend_request(1,2);
UPDATE Friends SET status='accepted' WHERE user_id=1 AND friend_id=2;

SELECT * FROM Users;
SELECT * FROM Posts;
SELECT * FROM Likes;
SELECT * FROM Friends;
SELECT * FROM user_log;
SELECT * FROM post_log;
SELECT * FROM like_log;
SELECT * FROM friend_log;
