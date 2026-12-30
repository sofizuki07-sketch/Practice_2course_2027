-- ============================================================
-- Схема БД ЦБС Петроградского района (PostgreSQL 16+)
-- ============================================================

CREATE TABLE libraries (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(255) NOT NULL,
    sigla_suffix VARCHAR(20) NOT NULL UNIQUE,
    address VARCHAR(255) NOT NULL,
    latitude NUMERIC(9,6) NOT NULL,
    longitude NUMERIC(9,6) NOT NULL,
    email VARCHAR(255),
    CONSTRAINT chk_library_latitude CHECK (latitude BETWEEN -90 AND 90),
    CONSTRAINT chk_library_longitude CHECK (longitude BETWEEN -180 AND 180)
);

-- Номер телефона однозначно определяется библиотекой и порядком вывода.
-- Один и тот же display_order можно использовать в разных библиотеках.
CREATE TABLE phones (
    library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    display_order SMALLINT NOT NULL,
    phone_number VARCHAR(30) NOT NULL,
    purpose TEXT,
    CONSTRAINT pk_phones PRIMARY KEY (library_id, display_order),
    CONSTRAINT chk_phone_order CHECK (display_order > 0)
);

-- Для одной библиотеки допускается не более одной ссылки на каждую платформу.
CREATE TABLE social_links (
    library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    platform VARCHAR(20) NOT NULL,
    display_name VARCHAR(150) NOT NULL,
    url TEXT NOT NULL,
    CONSTRAINT pk_social_links PRIMARY KEY (library_id, platform),
    CONSTRAINT chk_social_platform CHECK (platform IN ('vk', 'max'))
);

CREATE TABLE weekly_schedule (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    weekday_from SMALLINT NOT NULL,
    weekday_to SMALLINT NOT NULL,
    opens_at TIME NOT NULL,
    closes_at TIME NOT NULL,
    CONSTRAINT chk_weekday_from CHECK (weekday_from BETWEEN 1 AND 7),
    CONSTRAINT chk_weekday_to CHECK (weekday_to BETWEEN 1 AND 7),
    CONSTRAINT chk_weekday_range CHECK (weekday_from <= weekday_to),
    CONSTRAINT chk_open_close CHECK (opens_at < closes_at)
);

CREATE TABLE sanitary_days (
    id INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    weekday SMALLINT NOT NULL,
    occurrence SMALLINT NOT NULL,
    description TEXT NOT NULL,
    affects_open_status BOOLEAN NOT NULL DEFAULT FALSE,
    CONSTRAINT chk_sanitary_weekday CHECK (weekday BETWEEN 1 AND 7),
    CONSTRAINT chk_sanitary_occurrence CHECK (occurrence IN (-1, 1, 2, 3, 4, 5))
);

-- Исключение однозначно определяется библиотекой и календарной датой.
CREATE TABLE schedule_exceptions (
    library_id INTEGER NOT NULL REFERENCES libraries(id) ON DELETE CASCADE,
    exception_date DATE NOT NULL,
    is_closed BOOLEAN NOT NULL,
    opens_at TIME,
    closes_at TIME,
    description TEXT,
    CONSTRAINT pk_schedule_exceptions PRIMARY KEY (library_id, exception_date),
    CONSTRAINT chk_exception_times CHECK (
        (is_closed = TRUE AND opens_at IS NULL AND closes_at IS NULL)
        OR
        (is_closed = FALSE AND opens_at IS NOT NULL
         AND closes_at IS NOT NULL AND opens_at < closes_at)
    )
);

CREATE INDEX idx_weekly_schedule_library_id ON weekly_schedule(library_id);
CREATE INDEX idx_sanitary_days_library_id ON sanitary_days(library_id);
-- PK schedule_exceptions(library_id, exception_date) уже создаёт индекс
-- с нужным порядком столбцов, поэтому дополнительный индекс не требуется.
