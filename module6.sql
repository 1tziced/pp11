-- Архивация данных
-- Задача:
--   Создать архивную таблицу Shifts_Archive_2026_05
--   Скопировать в неё смены за май 2026 года
--   Удалить перенесённые записи из основной таблицы Shifts

USE TimeTrack;


-- Создание архивной таблицы Shifts_Archive_2026_05
-- Структура полностью повторяет Shifts + добавляем:
--   archived_at  — дата и время архивации
--   archive_note — примечание (опционально)

CREATE TABLE IF NOT EXISTS Shifts_Archive_2026_05 (
    shift_id        INT             NOT NULL,       -- исходный ID из Shifts
    employee_id     INT             NOT NULL,
    project_id      INT             NOT NULL,
    shift_date      DATE            NOT NULL,
    start_time      TIME            NOT NULL,
    end_time        TIME            NOT NULL,
    duration_hours  DECIMAL(6, 2)   NULL,
    total_amount    DECIMAL(12, 2)  NULL,
    created_at      DATETIME        NULL,
    archived_at     DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP,
    archive_note    VARCHAR(200)    DEFAULT 'Архив: май 2026',

    CONSTRAINT pk_archive_2026_05 PRIMARY KEY (shift_id)
);


-- Копирование смен за май 2026 в архив
-- Копируем только те записи, которых ещё нет в архиве (защита от повторного запуска скрипта)
INSERT INTO Shifts_Archive_2026_05 (
    shift_id, employee_id, project_id,
    shift_date, start_time, end_time,
    duration_hours, total_amount, created_at
)
SELECT
    shift_id, employee_id, project_id,
    shift_date, start_time, end_time,
    duration_hours, total_amount, created_at
FROM Shifts
WHERE shift_date BETWEEN '2026-05-01' AND '2026-05-31'
  AND shift_id NOT IN (SELECT shift_id FROM Shifts_Archive_2026_05);

-- Проверяем что скопировалось:
SELECT
    a.shift_id,
    e.full_name,
    p.project_code,
    a.shift_date,
    a.duration_hours,
    a.total_amount,
    a.archived_at
FROM Shifts_Archive_2026_05 a
JOIN Employees e ON a.employee_id = e.employee_id
JOIN Projects  p ON a.project_id  = p.project_id
ORDER BY a.shift_date, a.shift_id;


-- Удаление перенесённых записей из основной таблицы
-- удаляем только те записи, которые уже есть в архиве.
-- Это гарантирует что данные не потеряются при сбое.

DELETE FROM Shifts
WHERE shift_date BETWEEN '2026-05-01' AND '2026-05-31'
  AND shift_id IN (SELECT shift_id FROM Shifts_Archive_2026_05);


-- Проверка — что осталось в основной таблице

SELECT 'Записи в основной таблице Shifts после архивации:' AS '';
SELECT COUNT(*) AS remaining_shifts FROM Shifts;

SELECT 'Записи в архиве Shifts_Archive_2026_05:' AS '';
SELECT COUNT(*) AS archived_shifts FROM Shifts_Archive_2026_05;

-- Полный отчёт по архиву
SELECT
    a.shift_id,
    e.full_name        AS 'Сотрудник',
    p.project_code     AS 'Проект',
    a.shift_date       AS 'Дата',
    a.duration_hours   AS 'Часов',
    a.total_amount     AS 'Сумма',
    a.archived_at      AS 'Архивирован'
FROM Shifts_Archive_2026_05 a
JOIN Employees e ON a.employee_id = e.employee_id
JOIN Projects  p ON a.project_id  = p.project_id
ORDER BY a.shift_date, a.shift_id;


