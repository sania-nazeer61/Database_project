-- HOTEL MANAGEMENT SYSTEM 

-- CREATE DATABASE
CREATE DATABASE IF NOT EXISTS HotelDB;
USE HotelDB;

-- DROP OLD OBJECTS (SAFE RESET)

DROP VIEW IF EXISTS BookingDetails;

DROP TRIGGER IF EXISTS after_booking_insert;
DROP TRIGGER IF EXISTS after_booking_cancel;

DROP PROCEDURE IF EXISTS AddBooking;
DROP PROCEDURE IF EXISTS CancelBooking;
DROP PROCEDURE IF EXISTS UpdateBooking;

DROP TABLE IF EXISTS Booking_Audit;
DROP TABLE IF EXISTS Payments;
DROP TABLE IF EXISTS Bookings;
DROP TABLE IF EXISTS Rooms;
DROP TABLE IF EXISTS Users;

-- TABLES

CREATE TABLE Users (
    user_id INT AUTO_INCREMENT PRIMARY KEY,
    name VARCHAR(100) NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    phone VARCHAR(15) UNIQUE,
    role VARCHAR(20) DEFAULT 'customer',
    created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE Rooms (
    room_id INT AUTO_INCREMENT PRIMARY KEY,
    room_type VARCHAR(50) NOT NULL,
    price DECIMAL(10,2) NOT NULL CHECK (price > 0),
    status VARCHAR(20) DEFAULT 'available'
);

CREATE TABLE Bookings (
    booking_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT,
    room_id INT,
    check_in DATE NOT NULL,
    check_out DATE NOT NULL,
    total_amount DECIMAL(10,2),
    status VARCHAR(20) DEFAULT 'confirmed',

    CONSTRAINT chk_dates CHECK (check_out > check_in),

    FOREIGN KEY (user_id) REFERENCES Users(user_id) ON DELETE CASCADE,
    FOREIGN KEY (room_id) REFERENCES Rooms(room_id) ON DELETE CASCADE
);

CREATE TABLE Payments (
    payment_id INT AUTO_INCREMENT PRIMARY KEY,
    booking_id INT,
    amount DECIMAL(10,2),
    method VARCHAR(50),
    payment_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,

    FOREIGN KEY (booking_id) REFERENCES Bookings(booking_id) ON DELETE CASCADE
);

CREATE TABLE Booking_Audit (
    audit_id INT AUTO_INCREMENT PRIMARY KEY,
    booking_id INT,
    action VARCHAR(50),
    action_time TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);


-- INDEXES

CREATE INDEX idx_user_email ON Users(email);
CREATE INDEX idx_room_status ON Rooms(status);
CREATE INDEX idx_booking_user ON Bookings(user_id);
CREATE INDEX idx_booking_room ON Bookings(room_id);
CREATE INDEX idx_booking_dates ON Bookings(check_in, check_out);

-- VIEW (REPORTING)

CREATE VIEW BookingDetails AS
SELECT 
    b.booking_id,
    u.name AS customer_name,
    r.room_type,
    b.check_in,
    b.check_out,
    b.total_amount,
    b.status
FROM Bookings b
JOIN Users u ON b.user_id = u.user_id
JOIN Rooms r ON b.room_id = r.room_id;

-- STORED PROCEDURES

DELIMITER //

CREATE PROCEDURE AddBooking(
    IN p_user_id INT,
    IN p_room_id INT,
    IN p_check_in DATE,
    IN p_check_out DATE
)
BEGIN
    DECLARE room_price DECIMAL(10,2);
    DECLARE days INT;

    START TRANSACTION;

    -- prevent invalid dates
    IF p_check_out <= p_check_in THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Invalid date range!';
    END IF;

    -- prevent double booking
    IF EXISTS (
        SELECT 1 FROM Bookings
        WHERE room_id = p_room_id
        AND p_check_in < check_out
        AND p_check_out > check_in
    ) THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Room already booked!';
    END IF;

    -- get price
    SELECT price INTO room_price FROM Rooms WHERE room_id = p_room_id;

    SET days = DATEDIFF(p_check_out, p_check_in);

    -- insert booking
    INSERT INTO Bookings(user_id, room_id, check_in, check_out, total_amount)
    VALUES(p_user_id, p_room_id, p_check_in, p_check_out, room_price * days);

    COMMIT;
END //

DELIMITER ;

DELIMITER //

CREATE PROCEDURE CancelBooking(IN b_id INT)
BEGIN
    START TRANSACTION;

    -- check if booking exists
    IF NOT EXISTS (
        SELECT 1 FROM Bookings WHERE booking_id = b_id
    ) THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Booking ID does not exist!';
    END IF;
    
    ALTER TABLE Rooms
ADD CONSTRAINT chk_room_status
CHECK (status IN ('available', 'booked'));

    -- cancel booking
    UPDATE Bookings
    SET status = 'cancelled'
    WHERE booking_id = b_id;

    COMMIT;
END //

DELIMITER ;

DELIMITER //

CREATE PROCEDURE UpdateBooking(
    IN b_id INT,
    IN new_check_in DATE,
    IN new_check_out DATE
)
BEGIN
    START TRANSACTION;

    IF new_check_out <= new_check_in THEN
        ROLLBACK;
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Invalid date range!';
    END IF;

    UPDATE Bookings
    SET check_in = new_check_in,
        check_out = new_check_out
    WHERE booking_id = b_id;

    --  ADDED AUDIT (IMPORTANT FIX)
    INSERT INTO Booking_Audit(booking_id, action)
    VALUES (b_id, 'Booking Updated');

    COMMIT;
END //

DELIMITER ;

-- TRIGGERS

DELIMITER //

CREATE TRIGGER after_booking_insert
AFTER INSERT ON Bookings
FOR EACH ROW
BEGIN
    UPDATE Rooms SET status='booked'
    WHERE room_id = NEW.room_id;

    INSERT INTO Booking_Audit(booking_id, action)
    VALUES (NEW.booking_id, 'Booking Created');
END //

CREATE TRIGGER after_booking_cancel
AFTER UPDATE ON Bookings
FOR EACH ROW
BEGIN
    IF NEW.status='cancelled' THEN

        UPDATE Rooms SET status='available'
        WHERE room_id = NEW.room_id;

        INSERT INTO Booking_Audit(booking_id, action)
        VALUES (NEW.booking_id, 'Booking Cancelled');

    END IF;
END //

DELIMITER ;

-- SECURITY 

CREATE USER IF NOT EXISTS 'hotel_user'@'localhost' IDENTIFIED BY '1234';
CREATE USER IF NOT EXISTS 'hotel_admin'@'localhost' IDENTIFIED BY 'admin123';

CREATE ROLE IF NOT EXISTS admin_role;
CREATE ROLE IF NOT EXISTS staff_role;

GRANT ALL PRIVILEGES ON HotelDB.* TO admin_role;
GRANT SELECT, INSERT, UPDATE ON HotelDB.* TO staff_role;

GRANT admin_role TO 'hotel_admin'@'localhost';
GRANT staff_role TO 'hotel_user'@'localhost';

SET DEFAULT ROLE admin_role TO 'hotel_admin'@'localhost';
SET DEFAULT ROLE staff_role TO 'hotel_user'@'localhost';


--  DATA 

INSERT INTO Users (name, email, phone, role)
VALUES 
('Sania Nazeer', 'sania@gmail.com', '03234566785', 'customer'),
('Ali Hassan', 'ali.hassan@gmail.com', '03011223344', 'customer'),
('Ayesha Khan', 'ayesha.khan@gmail.com', '03123456789', 'customer'),
('Usman Tariq', 'usman.tariq@gmail.com', '03331234567', 'customer'),
('Fatima Noor', 'fatima.noor@gmail.com', '03455667788', 'customer');

INSERT INTO Rooms (room_type, price, status)
VALUES 
('Deluxe', 5000, 'available'),
('Single', 3000, 'available'),
('Suite', 8000, 'available'),
('Double', 4500, 'available'),
('Executive', 10000, 'available');

--  BOOKINGS

CALL AddBooking(1, 1, '2026-04-20', '2026-04-23');
CALL AddBooking(2, 2, '2026-04-21', '2026-04-24');
CALL AddBooking(3, 3, '2026-04-22', '2026-04-26');
CALL AddBooking(4, 4, '2026-04-23', '2026-04-25');
CALL AddBooking(5, 5, '2026-04-24', '2026-04-28');

-- PAYMENTS

INSERT INTO Payments (booking_id, amount, method)
VALUES 
(1, 15000, 'Card'),
(2, 9000, 'Cash'),
(3, 32000, 'JazzCash'),
(4, 9000, 'Card'),
(5, 32000, 'Cash');

-- FINAL OUTPUT CHECK

SELECT * FROM Users;
SELECT * FROM Rooms;
SELECT * FROM BookingDetails;
SELECT * FROM Payments;
SELECT * FROM Booking_Audit;