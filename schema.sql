-- ============================================================
-- schema.sql — реляционная схема коворкинга
-- ============================================================

CREATE EXTENSION IF NOT EXISTS btree_gist;

-- ---------- Пользователи ----------
CREATE TABLE app_user (
    user_id    BIGSERIAL PRIMARY KEY,                 -- суррогатный PK
    email      TEXT NOT NULL UNIQUE                   -- альтернативный ключ
               CHECK (position('@' in email) > 1),
    full_name  TEXT NOT NULL,
    role       TEXT NOT NULL DEFAULT 'client'         -- DEFAULT
               CHECK (role IN ('client','admin')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE  app_user IS 'Клиенты и администраторы коворкинга';
COMMENT ON COLUMN app_user.email IS 'Альтернативный ключ; логин и контакт';

-- ---------- Комнаты ----------
CREATE TABLE room (
    room_id        BIGSERIAL PRIMARY KEY,
    code           TEXT NOT NULL UNIQUE,              -- альтернативный ключ
    capacity       INT NOT NULL CHECK (capacity > 0),
    price_per_hour NUMERIC(10,2) NOT NULL CHECK (price_per_hour > 0),
    is_active      BOOLEAN NOT NULL DEFAULT true
);
COMMENT ON TABLE room IS 'Переговорные комнаты и рабочие места';

-- ---------- Тарифы ----------
CREATE TABLE tariff (
    tariff_id  BIGSERIAL PRIMARY KEY,
    name       TEXT NOT NULL UNIQUE,
    multiplier NUMERIC(4,2) NOT NULL CHECK (multiplier > 0)
);

-- ---------- M:N room <-> tariff ----------
CREATE TABLE room_tariff (
    room_id    BIGINT NOT NULL REFERENCES room(room_id)
               ON DELETE CASCADE,                     -- ассоциация: при удалении комнаты строки не нужны
    tariff_id  BIGINT NOT NULL REFERENCES tariff(tariff_id)
               ON DELETE RESTRICT,                    -- тариф-справочник; запрещаем удалять используемый
    valid_from DATE NOT NULL DEFAULT current_date,
    PRIMARY KEY (room_id, tariff_id)
);

-- ---------- Брони ----------
CREATE TABLE booking (
    booking_id  BIGSERIAL PRIMARY KEY,
    room_id     BIGINT NOT NULL REFERENCES room(room_id)
                ON DELETE RESTRICT,                   -- нельзя удалить комнату с историей броней
    user_id     BIGINT NOT NULL REFERENCES app_user(user_id)
                ON DELETE RESTRICT,                   -- нельзя удалить клиента с историей
    time_range  TSTZRANGE NOT NULL,
    status      TEXT NOT NULL DEFAULT 'pending_payment'
                CHECK (status IN ('pending_payment','active','cancelled','completed')),
    total_price NUMERIC(10,2) NOT NULL CHECK (total_price >= 0),
    created_at  TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT booking_no_overlap EXCLUDE USING gist (
        room_id WITH =,
        time_range WITH &&
    ) WHERE (status IN ('pending_payment','active'))
);
COMMENT ON CONSTRAINT booking_no_overlap ON booking
    IS 'Запрет пересечения активных броней одной комнаты';
COMMENT ON COLUMN booking.time_range IS 'Интервал брони; exclusion по room_id + time_range';

-- ---------- Платежи ----------
CREATE TABLE payment (
    payment_id BIGSERIAL PRIMARY KEY,
    booking_id BIGINT NOT NULL REFERENCES booking(booking_id)
               ON DELETE RESTRICT,                    -- платёж — финансовый документ, не удаляем
    amount     NUMERIC(10,2) NOT NULL CHECK (amount > 0),
    status     TEXT NOT NULL CHECK (status IN ('success','refunded','failed')),
    paid_at    TIMESTAMPTZ NOT NULL DEFAULT now()
);
-- одна успешная оплата на бронь
CREATE UNIQUE INDEX payment_one_success_per_booking
    ON payment (booking_id) WHERE (status = 'success');