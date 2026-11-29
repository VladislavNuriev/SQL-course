-- init.sql: только расширения, схема — в schema.sql
CREATE EXTENSION IF NOT EXISTS btree_gist;

CREATE TABLE app_user (
    user_id BIGSERIAL PRIMARY KEY,
    email TEXT NOT NULL UNIQUE CHECK (position('@' in email) > 1),
    full_name TEXT NOT NULL,
    role TEXT NOT NULL DEFAULT 'client'
        CHECK (role IN ('client','admin')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE room (
    room_id BIGSERIAL PRIMARY KEY,
    code TEXT NOT NULL UNIQUE,
    capacity INT NOT NULL CHECK (capacity > 0),
    price_per_hour NUMERIC(10,2) NOT NULL CHECK (price_per_hour > 0),
    is_active BOOLEAN NOT NULL DEFAULT true
);

CREATE TABLE booking (
    booking_id BIGSERIAL PRIMARY KEY,
    room_id BIGINT NOT NULL REFERENCES room(room_id) ON DELETE RESTRICT,
    user_id BIGINT NOT NULL REFERENCES app_user(user_id) ON DELETE RESTRICT,
    time_range TSTZRANGE NOT NULL,
    status TEXT NOT NULL DEFAULT 'pending_payment'
        CHECK (status IN ('pending_payment','active','cancelled','completed')),
    total_price NUMERIC(10,2) NOT NULL CHECK (total_price >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    -- запрет пересечения активных броней одной комнаты
    CONSTRAINT booking_no_overlap EXCLUDE USING gist (
        room_id WITH =,
        time_range WITH &&
    ) WHERE (status IN ('pending_payment','active'))
);

CREATE TABLE payment (
    payment_id BIGSERIAL PRIMARY KEY,
    booking_id BIGINT NOT NULL REFERENCES booking(booking_id) ON DELETE RESTRICT,
    amount NUMERIC(10,2) NOT NULL CHECK (amount > 0),
    paid_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    status TEXT NOT NULL CHECK (status IN ('success','refunded','failed'))
);

-- одна успешная оплата на бронь
CREATE UNIQUE INDEX payment_one_success_per_booking
    ON payment (booking_id) WHERE (status = 'success');