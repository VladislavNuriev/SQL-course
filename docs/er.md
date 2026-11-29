# ER-диаграмма (crow's foot)

```mermaid
erDiagram
    APP_USER ||--o{ BOOKING : "создаёт (1:N, обязат. со стороны booking)"
    ROOM ||--o{ BOOKING : "бронируется (1:N, обязат.)"
    BOOKING ||--o| PAYMENT : "оплачивается (1:1, необязат. со стороны payment)"
    PAYMENT ||--|{ PAYMENT_LINE : "содержит (1:N, обязат.)"
    ROOM ||--o{ ROOM_TARIFF : "имеет (1:N)"
    TARIFF ||--o{ ROOM_TARIFF : "применяется (1:N)"
    BOOKING ||--o{ BOOKING_EVENT : "порождает (1:N)"
    BOOKING_EVENT ||--o| BOOKING_EVENT : "предыдущее событие (рекурсивная 1:N)"

    APP_USER {
        bigint user_id PK "суррогатный"
        text email UK "альтернативный ключ"
        text full_name
        text role "client|admin"
        timestamptz created_at
    }
    ROOM {
        bigint room_id PK "суррогатный"
        text code UK "альтернативный ключ"
        int capacity
        numeric price_per_hour
        boolean is_active
    }
    TARIFF {
        bigint tariff_id PK
        text name UK
        numeric multiplier
    }
    ROOM_TARIFF {
        bigint room_id FK
        bigint tariff_id FK
        date valid_from
    }
    BOOKING {
        bigint booking_id PK
        bigint room_id FK
        bigint user_id FK
        tstzrange time_range
        text status
        numeric total_price
        timestamptz created_at
    }
    PAYMENT {
        bigint payment_id PK
        bigint booking_id FK,UK
        numeric amount
        text status
        timestamptz paid_at
    }
    PAYMENT_LINE {
        bigint payment_id FK "часть PK (слабая сущность)"
        int line_no "часть PK"
        text description
        numeric amount
    }
    BOOKING_EVENT {
        bigint event_id PK
        bigint booking_id FK
        bigint parent_event_id FK "рекурсивная ссылка"
        text event_type
        jsonb payload
        timestamptz created_at
    }
```

## Пояснения

- **M:N**: `ROOM` ↔ `TARIFF` через промежуточную `ROOM_TARIFF` (PK = room_id + tariff_id).
- **Рекурсивная связь**: `BOOKING_EVENT.parent_event_id → BOOKING_EVENT.event_id` — цепочка аудита.
- **Слабая сущность**: `PAYMENT_LINE` существует только внутри `PAYMENT`; PK составной (`payment_id`, `line_no`).
- **Многозначные атрибуты**: «тарифы комнаты» вынесены в `ROOM_TARIFF`; «строки платежа» — в `PAYMENT_LINE`.
- **Кардинальности** подписаны на диаграмме; обязательность: `BOOKING.room_id`/`user_id` — NOT NULL; `PAYMENT.booking_id` — необязателен со стороны брони (бронь может быть без оплаты).