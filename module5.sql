-- Хранимая процедура и триггер


USE TimeTrack;


CREATE TABLE IF NOT EXISTS Audit_Log (
    log_id        INT AUTO_INCREMENT PRIMARY KEY,
    table_name    VARCHAR(50)   NOT NULL,
    operation     VARCHAR(10)   NOT NULL,
    record_id     INT           NOT NULL,
    changed_field VARCHAR(50)   NULL,
    old_value     VARCHAR(255)  NULL,
    new_value     VARCHAR(255)  NULL,
    changed_by    VARCHAR(50)   NOT NULL DEFAULT (CURRENT_USER()),
    changed_at    DATETIME      NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ============================================================
-- ТРИГГЕР АУДИТА: фиксирует изменение суммы смены
-- ============================================================

DELIMITER $$
CREATE TRIGGER trg_audit_shift_update
AFTER UPDATE ON Shifts
FOR EACH ROW
BEGIN
    IF OLD.total_amount <> NEW.total_amount THEN
        INSERT INTO Audit_Log (table_name, operation, record_id, changed_field, old_value, new_value)
        VALUES ('Shifts', 'UPDATE', NEW.shift_id, 'total_amount',
                OLD.total_amount, NEW.total_amount);
    END IF;
END$$
DELIMITER ;

-- ============================================================
-- ТРИГГЕР ПРОВЕРКИ БИЗНЕС-ПРАВИЛА: смена не может быть длиннее 16 часов
-- ============================================================

DELIMITER $$
CREATE TRIGGER trg_check_shift_duration
BEFORE INSERT ON Shifts
FOR EACH ROW
BEGIN
    IF TIMESTAMPDIFF(HOUR, NEW.start_time, NEW.end_time) > 16 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Ошибка: продолжительность смены не может превышать 16 часов';
    END IF;
END$$
DELIMITER ;


-- VIEW: vw_shift_details
-- Представление для упрощённого доступа к данным смен
-- с подстановкой имени сотрудника и кода проекта вместо ID

CREATE OR REPLACE VIEW vw_shift_details AS
SELECT
    s.shift_id,
    e.tab_number,
    e.full_name      AS employee_name,
    g.grade_name,
    p.project_code,
    p.project_name,
    s.shift_date,
    s.start_time,
    s.end_time,
    s.duration_hours,
    s.total_amount
FROM Shifts s
JOIN Employees e ON s.employee_id = e.employee_id
JOIN Grades    g ON e.current_grade = g.grade_code
JOIN Projects  p ON s.project_id = p.project_id;

-- Пример использования: упрощённый запрос вместо тройного JOIN
SELECT * FROM vw_shift_details WHERE shift_date BETWEEN '2026-05-01' AND '2026-05-31';

-- ХРАНИМАЯ ПРОЦЕДУРА: GetEmployeeReport

-- Выводит для каждого сотрудника за указанный период:
--  количество отработанных смен
--  общее количество часов
--  итоговую сумму к оплате
-- Вызов: CALL GetEmployeeReport('2026-05-01', '2026-05-31');

DROP PROCEDURE IF EXISTS GetEmployeeReport;
DELIMITER $$
CREATE PROCEDURE GetEmployeeReport(
    IN p_date_from  DATE,
    IN p_date_to    DATE
)
BEGIN
    -- Проверка: дата начала не может быть позже даты конца
    IF p_date_from > p_date_to THEN
        SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'Ошибка: дата начала периода позже даты конца.';
    END IF;
    SELECT
        e.tab_number                        AS 'Таб. номер',
        e.full_name                         AS 'ФИО',
        g.grade_name                        AS 'Грейд',
        COUNT(s.shift_id)                   AS 'Кол-во смен',
        ROUND(SUM(s.duration_hours), 2)     AS 'Всего часов',
        ROUND(SUM(s.total_amount),   2)     AS 'Сумма к оплате (руб.)'
    FROM Employees e
    JOIN Grades g
        ON  e.current_grade = g.grade_code
    -- LEFT JOIN чтобы показывать сотрудников даже без смен в периоде
    LEFT JOIN Shifts s
        ON  s.employee_id = e.employee_id
        AND s.shift_date BETWEEN p_date_from AND p_date_to
    WHERE e.is_active = 1
    GROUP BY
        e.employee_id,
        e.tab_number,
        e.full_name,
        g.grade_name
    ORDER BY
        SUM(s.total_amount) DESC;

END$$
DELIMITER ;
-- --- Тест процедуры ---
CALL GetEmployeeReport('2026-05-01', '2026-05-31');



-- ТРИГГЕР: after_shift_insert
-- Срабатывает ПОСЛЕ добавления новой смены (AFTER INSERT).
-- Автоматически:
--   1. Вычисляет длительность в часах (ROUND до 2 знаков)
--   2. Находит актуальную ставку сотрудника на дату смены (из RateHistory — последняя запись, где effective_from <= shift_date)
--   3. Вычисляет итоговую сумму = duration_hours * hourly_rate
--   4. Обновляет поля duration_hours и total_amount в только что вставленной строке


DROP TRIGGER IF EXISTS after_shift_insert;

DELIMITER $$

CREATE TRIGGER after_shift_insert
AFTER INSERT ON Shifts
FOR EACH ROW
BEGIN
    DECLARE v_duration      DECIMAL(6, 2);
    DECLARE v_hourly_rate   DECIMAL(10, 2);
    DECLARE v_total         DECIMAL(12, 2);
    -- Считаем длительность в часах через TIMESTAMPDIFF по минутам
    SET v_duration = ROUND(
        TIMESTAMPDIFF(MINUTE,
            TIMESTAMP(NEW.shift_date, NEW.start_time),
            TIMESTAMP(NEW.shift_date, NEW.end_time)
        ) / 60.0,
        2
    );

    --    Получаем актуальную ставку сотрудника на дату смены
    --    Берём запись из RateHistory с максимальным effective_from,
    --    который не превышает дату смены
    SELECT hourly_rate
    INTO   v_hourly_rate
    FROM   RateHistory
    WHERE  employee_id   = NEW.employee_id
      AND  effective_from <= NEW.shift_date
    ORDER BY effective_from DESC
    LIMIT  1;
    -- Если ставка не найдена — ставим 0 (страховка от NULL)
    IF v_hourly_rate IS NULL THEN
        SET v_hourly_rate = 0;
    END IF;
    --  Итоговая сумма
    SET v_total = ROUND(v_duration * v_hourly_rate, 2);

    --  Обновляем только что вставленную запись
    UPDATE Shifts
    SET
        duration_hours = v_duration,
        total_amount   = v_total
    WHERE shift_id = NEW.shift_id;

END$$

DELIMITER ;


INSERT INTO Shifts (employee_id, project_id, shift_date, start_time, end_time)
VALUES (1, 2, '2026-05-15', '09:00:00', '13:30:00');
-- Иванова (ставка 1000 руб/час): 4.5 часа → 4500.00 руб.

-- Проверяем что триггер сработал:
SELECT
    s.shift_id,
    e.full_name,
    p.project_code,
    s.shift_date,
    s.start_time,
    s.end_time,
    s.duration_hours    AS 'Часов (авто)',
    s.total_amount      AS 'Сумма (авто)'
FROM Shifts s
JOIN Employees e ON s.employee_id = e.employee_id
JOIN Projects  p ON s.project_id  = p.project_id
WHERE s.shift_id = LAST_INSERT_ID();

-- Ещё один тест — Петров (ставка 2500 руб/час, с 01.06.2022)
INSERT INTO Shifts (employee_id, project_id, shift_date, start_time, end_time)
VALUES (2, 1, '2026-05-20', '10:00:00', '18:00:00');
-- Петров: 8 часов × 2500 = 20000 руб.

-- Полный отчёт по всем сменам
SELECT
    s.shift_id,
    e.full_name,
    p.project_code,
    s.shift_date,
    CONCAT(s.start_time, ' – ', s.end_time) AS 'Время',
    s.duration_hours,
    s.total_amount
FROM Shifts s
JOIN Employees e ON s.employee_id = e.employee_id
JOIN Projects  p ON s.project_id  = p.project_id
ORDER BY s.shift_date, s.shift_id;
