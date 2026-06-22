-- Создание служебной базы данных TimeTrack_Meta и таблицы SystemUsers

CREATE DATABASE IF NOT EXISTS TimeTrack_Meta
    CHARACTER SET utf8mb4
    COLLATE utf8mb4_unicode_ci;

USE TimeTrack_Meta;

CREATE TABLE IF NOT EXISTS SystemUsers (
    id          INT AUTO_INCREMENT PRIMARY KEY,
    username    VARCHAR(50)  NOT NULL UNIQUE,
    password    VARCHAR(255) NOT NULL,
    db_name     VARCHAR(50)  NOT NULL,
    created_at  DATETIME DEFAULT CURRENT_TIMESTAMP
);


-- Процедура генерации случайного пароля (5 символов)
-- Символы: a-z, A-Z, 0-9


DROP PROCEDURE IF EXISTS generate_random_password;

DELIMITER $$

CREATE PROCEDURE generate_random_password(OUT pwd VARCHAR(10))
BEGIN
    DECLARE chars VARCHAR(62) DEFAULT 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    SET pwd = CONCAT(
        SUBSTRING(chars, FLOOR(1 + RAND() * 62), 1),
        SUBSTRING(chars, FLOOR(1 + RAND() * 62), 1),
        SUBSTRING(chars, FLOOR(1 + RAND() * 62), 1),
        SUBSTRING(chars, FLOOR(1 + RAND() * 62), 1),
        SUBSTRING(chars, FLOOR(1 + RAND() * 62), 1)
    );
END$$

DELIMITER ;


-- Процедура — создаёт 10 пользователей, 10 баз данных,
-- настраивает права и записывает в SystemUsers


DROP PROCEDURE IF EXISTS setup_users_and_databases;

DELIMITER $$

CREATE PROCEDURE setup_users_and_databases()
BEGIN
    DECLARE i        INT DEFAULT 1;
    DECLARE uname    VARCHAR(50);
    DECLARE dbname   VARCHAR(50);
    DECLARE pwd      VARCHAR(10);

    -- Очищаем таблицу перед повторным запуском
    DELETE FROM TimeTrack_Meta.SystemUsers;

    WHILE i <= 10 DO
        SET uname  = CONCAT('user', i);
        SET dbname = CONCAT('BD', i);

        -- Генерируем случайный пароль
        CALL generate_random_password(pwd);

        -- Создаём базу данных
        SET @sql_create_db = CONCAT('CREATE DATABASE IF NOT EXISTS `', dbname, '` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci');
        PREPARE stmt FROM @sql_create_db;
        EXECUTE stmt;
        DEALLOCATE PREPARE stmt;

        -- Удаляем пользователя если уже существует (для повторного запуска)
        SET @sql_drop_user = CONCAT('DROP USER IF EXISTS ''', uname, '''@''localhost''');
        PREPARE stmt FROM @sql_drop_user;
        EXECUTE stmt;
        DEALLOCATE PREPARE stmt;

        -- Создаём пользователя с паролем
        SET @sql_create_user = CONCAT(
            'CREATE USER ''', uname, '''@''localhost'' IDENTIFIED BY ''', pwd, ''''
        );
        PREPARE stmt FROM @sql_create_user;
        EXECUTE stmt;
        DEALLOCATE PREPARE stmt;

        -- Даём права только на свою базу данных
        SET @sql_grant = CONCAT(
            'GRANT ALL PRIVILEGES ON `', dbname, '`.* TO ''', uname, '''@''localhost'''
        );
        PREPARE stmt FROM @sql_grant;
        EXECUTE stmt;
        DEALLOCATE PREPARE stmt;

        -- Записываем в таблицу SystemUsers (пароль в открытом виде — Модуль 1)
        INSERT INTO TimeTrack_Meta.SystemUsers (username, password, db_name)
        VALUES (uname, pwd, dbname);

        SET i = i + 1;
    END WHILE;

    -- Применяем изменения прав
    FLUSH PRIVILEGES;

    -- Выводим результат
    SELECT 
        id,
        username,
        password AS plain_password,
        db_name,
        created_at
    FROM TimeTrack_Meta.SystemUsers
    ORDER BY id;

END$$

DELIMITER ;


-- запускаем процедуру
CALL setup_users_and_databases();

-- Проверка — смотрим что получилось
SELECT * FROM TimeTrack_Meta.SystemUsers;
