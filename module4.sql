-- Создание базы данных TimeTrack
CREATE DATABASE IF NOT EXISTS TimeTrack
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE TimeTrack;

-- ТАБЛИЦА 1: Grades


CREATE TABLE IF NOT EXISTS Grades (
    grade_code      VARCHAR(5)      NOT NULL,
    grade_name      VARCHAR(50)     NOT NULL,
    base_rate       DECIMAL(10, 2)  NOT NULL,
    coefficient     DECIMAL(4, 2)   NOT NULL DEFAULT 1.00,

    CONSTRAINT pk_grades PRIMARY KEY (grade_code)
);


-- ТАБЛИЦА 2: Employees


CREATE TABLE IF NOT EXISTS Employees (
    employee_id     INT             NOT NULL AUTO_INCREMENT,
    tab_number      VARCHAR(10)     NOT NULL UNIQUE,
    full_name       VARCHAR(150)    NOT NULL,
    position        VARCHAR(100)    NOT NULL,
    current_grade   VARCHAR(5)      NOT NULL,        -- FK → Grades
    hire_date       DATE            NOT NULL,
    is_active       TINYINT(1)      NOT NULL DEFAULT 1,

    CONSTRAINT pk_employees  PRIMARY KEY (employee_id),
    CONSTRAINT fk_emp_grade  FOREIGN KEY (current_grade)
        REFERENCES Grades(grade_code)
        ON UPDATE CASCADE
        ON DELETE RESTRICT
);


-- ТАБЛИЦА 3: Projects


CREATE TABLE IF NOT EXISTS Projects (
    project_id      INT             NOT NULL AUTO_INCREMENT,
    project_code    VARCHAR(20)     NOT NULL UNIQUE,
    project_name    VARCHAR(200)    NOT NULL,
    budget          DECIMAL(15, 2)  NOT NULL DEFAULT 0,
    manager_id      INT             NOT NULL,        -- FK → Employees
    status          ENUM('активен', 'закрыт') NOT NULL DEFAULT 'активен',
    created_at      DATE            NOT NULL DEFAULT (CURRENT_DATE),

    CONSTRAINT pk_projects      PRIMARY KEY (project_id),
    CONSTRAINT fk_proj_manager  FOREIGN KEY (manager_id)
        REFERENCES Employees(employee_id)
        ON DELETE RESTRICT
);


-- ТАБЛИЦА 4: RateHistory


CREATE TABLE IF NOT EXISTS RateHistory (
    rate_id         INT             NOT NULL AUTO_INCREMENT,
    employee_id     INT             NOT NULL,        -- FK → Employees
    grade_code      VARCHAR(5)      NOT NULL,        -- FK → Grades
    hourly_rate     DECIMAL(10, 2)  NOT NULL,
    effective_from  DATE            NOT NULL,

    CONSTRAINT pk_rate_history   PRIMARY KEY (rate_id),
    CONSTRAINT fk_rate_employee  FOREIGN KEY (employee_id)
        REFERENCES Employees(employee_id)
        ON DELETE CASCADE,
    CONSTRAINT fk_rate_grade     FOREIGN KEY (grade_code)
        REFERENCES Grades(grade_code)
        ON UPDATE CASCADE,
    CONSTRAINT uq_rate_date      UNIQUE (employee_id, effective_from)
);


-- ТАБЛИЦА 5: Shifts


CREATE TABLE IF NOT EXISTS Shifts (
    shift_id        INT             NOT NULL AUTO_INCREMENT,
    employee_id     INT             NOT NULL,        -- FK → Employees
    project_id      INT             NOT NULL,        -- FK → Projects
    shift_date      DATE            NOT NULL,
    start_time      TIME            NOT NULL,
    end_time        TIME            NOT NULL,
    duration_hours  DECIMAL(6, 2)   NULL,            -- заполняет триггер
    total_amount    DECIMAL(12, 2)  NULL,            -- заполняет триггер
    created_at      DATETIME        DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT pk_shifts       PRIMARY KEY (shift_id),
    CONSTRAINT fk_shift_emp    FOREIGN KEY (employee_id)
        REFERENCES Employees(employee_id)
        ON DELETE RESTRICT,
    CONSTRAINT fk_shift_proj   FOREIGN KEY (project_id)
        REFERENCES Projects(project_id)
        ON DELETE RESTRICT,
    CONSTRAINT chk_shift_time  CHECK (end_time > start_time)
);


-- ИНДЕКСЫ

CREATE INDEX idx_shifts_date      ON Shifts(shift_date);
CREATE INDEX idx_shifts_employee  ON Shifts(employee_id);
CREATE INDEX idx_shifts_project   ON Shifts(project_id);
CREATE INDEX idx_rate_employee    ON RateHistory(employee_id, effective_from);


-- ТЕСТОВЫЕ ДАННЫЕ


-- Grades
INSERT INTO Grades (grade_code, grade_name, base_rate, coefficient) VALUES
    ('G1', 'Junior', 500.00,  1.00),
    ('G2', 'Middle', 1000.00, 1.50),
    ('G3', 'Senior', 1800.00, 2.00),
    ('G4', 'Lead',   2500.00, 2.80);

-- Employees 
INSERT INTO Employees (tab_number, full_name, position, current_grade, hire_date) VALUES
    ('1001', 'Иванова Анна Сергеевна',     'Разработчик', 'G2', '2023-03-15'),
    ('1002', 'Петров Сергей Иванович',      'Техлид',      'G4', '2020-01-10'),
    ('1003', 'Смирнов Дмитрий Алексеевич', 'Стажёр',      'G1', '2025-09-01');

-- Projects 
INSERT INTO Projects (project_code, project_name, budget, manager_id, status) VALUES
    ('PRJ-01', 'Мобильное приложение «TimeKeeper»',   2500000.00, 1, 'активен'),
    ('PRJ-02', 'Интеграция с корпоративным порталом', 1200000.00, 2, 'активен'),
    ('PRJ-03', 'Рефакторинг легаси',                   800000.00, 3, 'закрыт');

-- RateHistory
INSERT INTO RateHistory (employee_id, grade_code, hourly_rate, effective_from) VALUES
    (1, 'G2', 1000.00, '2023-03-15'),
    (2, 'G3', 1800.00, '2020-01-10'),
    (2, 'G4', 2500.00, '2022-06-01'),
    (3, 'G1',  500.00, '2025-09-01');

-- Shifts
INSERT INTO Shifts (employee_id, project_id, shift_date, start_time, end_time, duration_hours, total_amount) VALUES
    (1, 1, '2026-05-10', '10:00:00', '14:00:00', 4.00,  4000.00),
    (1, 2, '2026-05-10', '15:00:00', '18:30:00', 3.50,  3500.00),
    (2, 1, '2026-05-10', '11:00:00', '19:00:00', 8.00, 20000.00),
    (3, 3, '2026-05-11', '09:30:00', '13:00:00', 3.50,  1750.00);
    
    
    
-- Дополнительные сотрудники
INSERT INTO Employees (tab_number, full_name, position, current_grade, hire_date) VALUES
    ('1004', 'Кузнецова Ольга Викторовна',  'Аналитик',     'G2', '2022-11-20'),
    ('1005', 'Орлов Игорь Павлович',         'Разработчик',  'G3', '2021-05-12'),
    ('1006', 'Васильева Мария Андреевна',    'Тестировщик',  'G1', '2026-02-01'),
    ('1007', 'Никитин Артём Олегович',       'Разработчик',  'G2', '2023-07-18'),
    ('1008', 'Соколова Дарья Игоревна',      'Дизайнер',     'G2', '2024-01-09');

-- Дополнительные проекты
INSERT INTO Projects (project_code, project_name, budget, manager_id, status) VALUES
    ('PRJ-04', 'Внедрение CRM-системы',     1800000.00, 4, 'активен'),
    ('PRJ-05', 'Аналитическая платформа',   2200000.00, 5, 'активен');

-- Ставки для новых сотрудников
INSERT INTO RateHistory (employee_id, grade_code, hourly_rate, effective_from) VALUES
    (4, 'G2', 1000.00, '2022-11-20'),
    (5, 'G3', 1800.00, '2021-05-12'),
    (6, 'G1',  500.00, '2026-02-01'),
    (7, 'G2', 1000.00, '2023-07-18'),
    (8, 'G2', 1000.00, '2024-01-09');

-- Дополнительные смены (расширяем до ~20 записей)
INSERT INTO Shifts (employee_id, project_id, shift_date, start_time, end_time, duration_hours, total_amount) VALUES
    (4, 4, '2026-05-12', '09:00:00', '17:00:00', 8.00,  8000.00),
    (5, 4, '2026-05-12', '10:00:00', '18:00:00', 8.00, 14400.00),
    (6, 5, '2026-05-13', '08:30:00', '12:30:00', 4.00,  2000.00),
    (7, 1, '2026-05-13', '13:00:00', '17:00:00', 4.00,  4000.00),
    (8, 2, '2026-05-14', '09:00:00', '15:00:00', 6.00,  6000.00),
    (1, 3, '2026-05-14', '10:00:00', '16:00:00', 6.00,  6000.00),
    (2, 4, '2026-05-15', '08:00:00', '20:00:00', 12.00, 30000.00),
    (3, 5, '2026-05-15', '09:00:00', '13:00:00', 4.00,  2000.00),
    (4, 1, '2026-05-16', '09:00:00', '17:00:00', 8.00,  8000.00),
    (5, 2, '2026-05-16', '10:00:00', '14:00:00', 4.00,  7200.00),
    (6, 3, '2026-05-17', '08:00:00', '12:00:00', 4.00,  2000.00),
    (7, 4, '2026-05-17', '13:00:00', '19:00:00', 6.00,  6000.00),
    (8, 5, '2026-05-18', '09:00:00', '13:00:00', 4.00,  4000.00),
    (1, 2, '2026-05-19', '11:00:00', '15:00:00', 4.00,  4000.00),
    (2, 1, '2026-05-19', '09:00:00', '18:00:00', 9.00, 22500.00),
    (3, 4, '2026-05-20', '10:00:00', '14:30:00', 4.50,  2250.00);

-- ПРОВЕРКА

SELECT 'Грейды:' AS '';
SELECT * FROM Grades;

SELECT 'Сотрудники:' AS '';
SELECT e.tab_number, e.full_name, e.position, g.grade_name, e.hire_date
FROM Employees e
JOIN Grades g ON e.current_grade = g.grade_code;

SELECT 'Проекты:' AS '';
SELECT p.project_code, p.project_name, p.budget, e.full_name AS manager, p.status
FROM Projects p
JOIN Employees e ON p.manager_id = e.employee_id;

SELECT 'История ставок:' AS '';
SELECT rh.rate_id, e.full_name, g.grade_name, rh.hourly_rate, rh.effective_from
FROM RateHistory rh
JOIN Employees e ON rh.employee_id = e.employee_id
JOIN Grades g ON rh.grade_code = g.grade_code
ORDER BY e.employee_id, rh.effective_from;

SELECT 'Смены:' AS '';
SELECT s.shift_id, e.full_name, p.project_code,
       s.shift_date, s.start_time, s.end_time,
       s.duration_hours, s.total_amount
FROM Shifts s
JOIN Employees e ON s.employee_id = e.employee_id
JOIN Projects  p ON s.project_id  = p.project_id
ORDER BY s.shift_date, s.start_time;
