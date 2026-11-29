-- ============================================================
-- 02_constraints.sql — проверка ограничений
-- Позитивные тесты выполняются подряд.
-- Негативные — закомментированы; раскомментируйте по одному,
-- ожидается ошибка, указанная в комментарии.
-- ============================================================

-- ---------- CHECK: email содержит @ ----------
-- Позитив
INSERT INTO app_user (email, full_name) VALUES ('ok@example.com', 'OK User');
-- Негатив: ожидается ERROR: new row for relation "app_user" violates check constraint
-- INSERT INTO app_user (email, full_name) VALUES ('no-at-sign', 'Bad User');

-- ---------- UNIQUE: email ----------
-- Негатив: ожидается ERROR: duplicate key value violates unique constraint
-- INSERT INTO app_user (email, full_name) VALUES ('ok@example.com', 'Dup');

-- ---------- CHECK: capacity > 0 ----------
INSERT INTO room (code, capacity, price_per_hour) VALUES ('B201', 8, 900.00);
-- Негатив: ожидается ERROR: violates check constraint "room_capacity_check"
-- INSERT INTO room (code, capacity, price_per_hour) VALUES ('B202', 0, 500);

-- ---------- CHECK: price_per_hour > 0 ----------
-- Негатив: ожидается ERROR: violates check constraint "room_price_per_hour_check"
-- INSERT INTO room (code, capacity, price_per_hour) VALUES ('B203', 4, -10);

-- ---------- DEFAULT: role='client' ----------
INSERT INTO app_user (email, full_name) VALUES ('default@example.com', 'Default Role');
SELECT email, role FROM app_user WHERE email = 'default@example.com'; -- role = client

-- ---------- M:N: room_tariff ----------
INSERT INTO tariff (name, multiplier) VALUES ('day', 1.00), ('night', 0.80);
INSERT INTO room_tariff (room_id, tariff_id)
SELECT r.room_id, t.tariff_id FROM room r, tariff t
WHERE r.code = 'B201' AND t.name = 'day';

-- ---------- FK: booking.room_id -> room ----------
INSERT INTO booking (room_id, user_id, time_range, total_price, status)
SELECT r.room_id, u.user_id,
       tstzrange('2026-12-10 10:00+00','2026-12-10 12:00+00','[)'),
       1800.00, 'pending_payment'
FROM room r, app_user u
WHERE r.code = 'B201' AND u.email = 'ok@example.com';
-- Негатив: ожидается ERROR: violates foreign key constraint "booking_room_id_fkey"
-- INSERT INTO booking (room_id, user_id, time_range, total_price)
-- VALUES (999999, 1, tstzrange('2026-12-10 13:00+00','2026-12-10 14:00+00','[)'), 100);

-- ---------- EXCLUDE: пересечение броней ----------
UPDATE booking SET status = 'active'
WHERE booking_id = (SELECT max(booking_id) FROM booking);
-- Негатив: ожидается ERROR: conflicting key value violates exclusion constraint "booking_no_overlap"
-- INSERT INTO booking (room_id, user_id, time_range, total_price, status)
-- SELECT r.room_id, u.user_id,
--        tstzrange('2026-12-10 11:00+00','2026-12-10 13:00+00','[)'),
--        1800.00, 'active'
-- FROM room r, app_user u
-- WHERE r.code = 'B201' AND u.email = 'ok@example.com';

-- ---------- UNIQUE partial: одна успешная оплата ----------
INSERT INTO payment (booking_id, amount, status)
SELECT booking_id, 1800.00, 'success' FROM booking ORDER BY booking_id DESC LIMIT 1;
-- Негатив: ожидается ERROR: duplicate key value violates unique constraint
-- INSERT INTO payment (booking_id, amount, status)
-- SELECT booking_id, 1800.00, 'success' FROM booking ORDER BY booking_id DESC LIMIT 1;

-- ---------- ON DELETE RESTRICT: нельзя удалить комнату с бронью ----------
-- Негатив: ожидается ERROR: update or delete on table "room" violates foreign key constraint
-- DELETE FROM room WHERE code = 'B201';