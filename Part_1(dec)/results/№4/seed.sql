-- ============================================================
-- Заполнение БД ЦБС Петроградского района (9 библиотек)
-- library_id во всех дочерних таблицах — INTEGER из libraries.id.
-- Сигла используется только для удобного сопоставления при вставке.
-- ============================================================

BEGIN;

-- ID библиотек задаются явно, чтобы seed был воспроизводимым:
-- 1=C, 2=L, 3=KO, 4=VIL, 5=BKG, 6=G, 7=D2, 8=2, 9=D.
-- OVERRIDING SYSTEM VALUE разрешает явную вставку в IDENTITY.
INSERT INTO libraries (id, name, sigla_suffix, address, latitude, longitude, email)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 'ЦРБ им. А. С. Пушкина', 'C',
     'Большой пр. П.С., д. 73/36', 59.964944, 30.311071, 'petr-crb@mail.ru'),
    (2, 'Библиотека на Карповке', 'L',
     'наб. р. Карповки, д. 28', 59.969443, 30.302429, 'bibllav@yandex.ru'),
    (3, 'Библиотека Кировских островов', 'KO',
     'Кемская ул., д. 8/3', 59.973577, 30.260882, 'krest.bibl@mail.ru'),
    (4, 'Библиотека им. В. И. Ленина', 'VIL',
     'ул. Воскова, д. 2', 59.957534, 30.302950, 'liblenina-reader@mail.ru'),
    (5, 'Библиотека книжных героев', 'BKG',
     'ул. Ленина, д. 20', 59.962174, 30.303912, 'bkg_book@mail.ru'),
    (6, 'Юношеская библиотека им. А. П. Гайдара', 'G',
     'Большой пр. П.С., д. 18А, 4 этаж', 59.955399, 30.294758, 'gaidara-spb@mail.ru'),
    (7, '2-я детская библиотека', 'D2',
     'Татарский пер., д. 1', 59.953209, 30.305843, '2child.library@mail.ru'),
    (8, '3-я районная библиотека', '2',
     'Троицкая пл. П.С., д. 1', 59.952921, 30.327852, 'troickaya1@mail.ru'),
    (9, 'ЦРДБ: отдел для подростков и молодёжи', 'D',
     'Большой пр. П.С., д. 65, 2 этаж', 59.963773, 30.309257, 'petr-crdb@mail.ru');

-- После явной вставки синхронизируем identity-последовательность.
SELECT setval(
    pg_get_serial_sequence('libraries', 'id'),
    (SELECT MAX(id) FROM libraries),
    TRUE
);

-- Составной PK: (library_id, display_order).
-- library_id здесь везде INTEGER, а не VARCHAR-сигла.
INSERT INTO phones (library_id, phone_number, display_order)
VALUES
    (1, '8 (812) 346-26-07', 1),
    (1, '8 (812) 417-34-25', 2),
    (1, '8 (911) 989-44-95', 3),
    (2, '8 (812) 346-09-17', 1),
    (2, '8 (911) 989-45-87', 2),
    (3, '8 (812) 235-01-63', 1),
    (3, '8 (911) 989-43-28', 2),
    (4, '8 (812) 232-40-62', 1),
    (4, '8 (911) 989-45-28', 2),
    (5, '8 (812) 246-77-78', 1),
    (5, '8 (812) 246-77-79', 2),
    (5, '8 (911) 989-42-56', 3),
    (6, '8 (812) 235-35-96', 1),
    (6, '8 (911) 989-36-20', 2),
    (7, '8 (812) 232-21-64', 1),
    (7, '8 (981) 745-12-07', 2),
    (8, '8 (812) 232-58-36', 1),
    (8, '8 (911) 989-35-91', 2),
    (9, '8 (812) 232-41-29', 1),
    (9, '8 (911) 989-45-20', 2);

-- Составной PK: (library_id, platform).
INSERT INTO social_links (library_id, platform, display_name, url)
VALUES
    (1, 'vk', 'crbpushkina', 'https://vk.com/crbpushkina'),
    (1, 'max', 'Центральная районная библиотека Пушкина', 'https://max.ru/u/f9LHodD0cOIKIvb-TYZKFhBxogvYK-H1Y2lZsdN4U0EhEAD_SbpDRjF9AjM'),
    (2, 'vk', 'libkarpovka', 'http://vk.com/libkarpovka'),
    (2, 'max', 'Библиотека на Карповке', 'https://max.ru/u/f9LHodD0cOKqS2WKO-_Shg7nKMeZVDSKnyG5gOXUOy_VIhPRulMnNAVLzk0'),
    (3, 'vk', 'islandlib', 'https://vk.com/islandlib'),
    (3, 'max', 'Библиотека Кировских островов', 'https://max.ru/u/f9LHodD0cOIMqq_bcUxN5wTjmHtYce3o3XNevW-tSfEH9rBUGwVF1fdlGM4'),
    (4, 'vk', 'liblenina', 'http://vk.com/liblenina'),
    (4, 'max', 'Библиотека Ленина', 'https://max.ru/u/f9LHodD0cOKqS2WKO-_Shg7nKMeZVDSKnyG5gOXUOy_VIhPRulMnNAVLzk0'),
    (5, 'vk', 'crdbpetr', 'http://vk.com/crdbpetr'),
    (5, 'max', 'bkg_books', 'https://max.ru/u/f9LHodD0cOKiCQVS5SQIxUBJDV8Ogynq4qo0t4VLtMekUV-y6FApTqIXqao'),
    (6, 'vk', 'gaidaralib', 'https://vk.com/gaidaralib'),
    (6, 'max', 'Юношеская библиотека имени Аркадия Гайдара', 'https://max.ru/u/f9LHodD0cOJ4pgJE4RTi7D4fUMwRTbQlZkuLZh0_nogcOOckS7cejPd3B6c'),
    (7, 'vk', 'izigorod', 'https://vk.com/izigorod'),
    (7, 'max', 'Библиотека на Кронверкском', 'https://max.ru/u/f9LHodD0cOLKf6LvD4P_we-qvpvW-C8FIIuCHkqDQ1CsV_fGltQEz40ZH2g'),
    (8, 'vk', 'troick_lib', 'https://vk.com/troick_lib'),
    (8, 'max', 'Библиотека на Троицкой', 'https://max.ru/u/f9LHodD0cOK2eyFrhuL8olFv_xft6ZEzGRhPImb5ZiibtxiS1ImbzBXrGdE'),
    (9, 'vk', 'crdbyouth', 'https://vk.com/crdbyouth'),
    (9, 'max', 'ЦРДБ Большой проспект', 'https://max.ru/u/f9LHodD0cOKwIyb8bJ27jTtWu-j89ULzLyP0yDXS8Pg08NuNVWhnl1J1y-A');

-- weekly_schedule.id и sanitary_days.id создаются автоматически (IDENTITY).
INSERT INTO weekly_schedule (library_id, weekday_from, weekday_to, opens_at, closes_at)
VALUES
    (1, 1, 6, '11:00', '19:00'),
    (2, 1, 7, '10:00', '20:00'),
    (3, 2, 6, '11:00', '19:00'),
    (3, 7, 7, '12:00', '20:00'),
    (4, 1, 7, '09:00', '21:00'),
    (5, 1, 7, '10:00', '20:00'),
    (6, 1, 5, '12:00', '20:00'),
    (6, 6, 6, '11:00', '19:00'),
    (7, 1, 5, '10:00', '20:00'),
    (7, 6, 7, '11:00', '19:00'),
    (8, 1, 4, '11:00', '19:00'),
    (8, 7, 7, '11:00', '19:00'),
    (9, 2, 6, '10:00', '20:00');

INSERT INTO sanitary_days (library_id, weekday, occurrence, description, affects_open_status)
VALUES
    (1, 4, -1, 'Последний четверг месяца — санитарный день', FALSE),
    (2, 4, -1, 'Последний четверг месяца — санитарный день', FALSE),
    (3, 4, -1, 'Последний четверг месяца — санитарный день', FALSE),
    (4, 4, -1, 'Последний четверг месяца — санитарный день', FALSE),
    (5, 4, -1, 'Последний четверг месяца — санитарный день', FALSE),
    (6, 4, -1, 'Последний четверг месяца — санитарный день', FALSE),
    (7, 4, -1, 'Последний четверг месяца — санитарный день', FALSE),
    (8, 4, -1, 'Последний четверг месяца — санитарный день', FALSE),
    (9, 4, -1, 'Последний четверг месяца — санитарный день', FALSE);

-- Таблица schedule_exceptions пока пустая: записи добавляются при появлении
-- подтверждённых разовых изменений. Её PK — (library_id, exception_date).

COMMIT;
