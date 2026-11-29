-- ============================================================
-- Smoke-тесты для коворкинга (клиент + оплата)
-- Выполнять в psql или pgAdmin Query Tool по порядку.
-- Пункты 1-6 должны выполняться успешно.
-- Пункты 7-8 — негативные тесты, ожидается ОШИБКА.
-- ============================================================

-- 1. Версия СУБД
SELECT version();

-- 2. Вставка корректных данных
INSERT INTO room (code, capacity, price_per_hour)
VALUES ('A101', 4, 500.00),
       ('A102', 6, 750.00);

INSERT INTO app_user (email, full_name, role)
VALUES ('alice@example.com', 'Alice', 'client'),
       ('admin@example.com', 'Admin', 'admin');

-- 3. Чтение
SELECT * FROM room;
SELECT * FROM app_user;

-- 4. Создание брони (pending_payment)
INSERT INTO booking (room_id, user_id, time_range, total_price, status)
SELECT r.room_id, u.user_id,
       tstzrange('2026-12-01 10:00+00', '2026-12-01 12:00+00', '[)'),
       1000.00, 'pending_payment'
FROM room r, app_user u
WHERE r.code = 'A101' AND u.email = 'alice@example.com';

-- 5. Оплата брони
INSERT INTO payment (booking_id, amount, status)
SELECT booking_id, 1000.00, 'success'
FROM booking
WHERE status = 'pending_payment'
ORDER BY booking_id DESC
LIMIT 1;

UPDATE booking SET status = 'active'
WHERE booking_id = (SELECT booking_id FROM payment ORDER BY payment_id DESC LIMIT 1);

-- 6. Проверка связей: бронь + платёж + комната + клиент
SELECT b.booking_id, r.code, u.email, b.time_range, b.status, p.amount, p.status AS pay_status
FROM booking b
JOIN room r ON r.room_id = b.room_id
JOIN app_user u ON u.user_id = b.user_id
LEFT JOIN payment p ON p.booking_id = b.booking_id
ORDER BY b.booking_id;

-- ============================================================
-- НЕГАТИВНЫЕ ТЕСТЫ — выполнять по одному, ожидается ошибка
-- ============================================================

-- 7. Негативный тест FK: несуществующая комната и пользователь
-- ОЖИДАЕТСЯ: ERROR: insert or update on table "booking" violates foreign key constraint
-- INSERT INTO booking (room_id, user_id, time_range, total_price)
-- VALUES (999999, 999999, tstzrange('2026-12-02 10:00+00','2026-12-02 11:00+00','[)'), 500);

-- 8. Негативный тест пересечения броней (EXCLUDE):
-- та же комната, пересекающийся интервал, статус active
-- ОЖИДАЕТСЯ: ERROR: conflicting key value violates exclusion constraint "booking_no_overlap"
-- INSERT INTO booking (room_id, user_id, time_range, total_price, status)
-- SELECT r.room_id, u.user_id,
--        tstzrange('2026-12-01 11:00+00','2026-12-01 13:00+00','[)'),
--        1000.00, 'active'
-- FROM room r, app_user u
-- WHERE r.code = 'A101' AND u.email = 'alice@example.com';