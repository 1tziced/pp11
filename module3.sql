
-- Резервное копирование и восстановление БД TimeTrack_Meta


-- ЧАСТЬ А: Команды для терминала (cmd / PowerShell / bash)


-- --- СОЗДАНИЕ РЕЗЕРВНОЙ КОПИИ ---
-- Запустите в терминале (замените путь и пароль на свои):
--   Windows:
--   mysqldump -u root -p TimeTrack_Meta > C:\Backup\TimeTrack_Meta_backup.sql
--   Mac / Linux:
--   mysqldump -u root -p TimeTrack_Meta > ~/backup/TimeTrack_Meta_backup.sql
-- После ввода команды MySQL попросит пароль root.


-- --- ВОССТАНОВЛЕНИЕ ИЗ РЕЗЕРВНОЙ КОПИИ ---
-- Сначала создайте пустую БД (если она удалена):
--   mysql -u root -p -e "CREATE DATABASE IF NOT EXISTS TimeTrack_Meta CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
-- Затем восстановите:
--   Windows:
--   mysql -u root -p TimeTrack_Meta < C:\Backup\TimeTrack_Meta_backup.sql
--   Mac / Linux:
--   mysql -u root -p TimeTrack_Meta < ~/backup/TimeTrack_Meta_backup.sql


-- SQL-скрипты внутри MySQL Workbench
-- Проверка — смотрим что есть в базе перед бэкапом
USE TimeTrack_Meta;

SELECT 'Таблицы в базе TimeTrack_Meta:' AS info;
SHOW TABLES;

SELECT 'Данные в SystemUsers:' AS info;
SELECT id, username, db_name, is_encrypted, created_at
FROM SystemUsers
ORDER BY id;

-- После восстановления из бэкапа запустите эти же запросы — данные должны совпадать.


-- Скрипт восстановления с проверкой целостности
-- Запускать ПОСЛЕ восстановления из бэкапа для проверки:
USE TimeTrack_Meta;
-- Проверяем что таблица существует и данные на месте
SELECT 
    COUNT(*)                          AS total_users,
    SUM(is_encrypted = 1)             AS encrypted_count,
    SUM(is_encrypted = 0)             AS plain_count,
    MIN(created_at)                   AS oldest_record,
    MAX(created_at)                   AS newest_record
FROM SystemUsers;

-- Проверяем что все 10 пользователей восстановились
SELECT username, db_name, is_encrypted
FROM SystemUsers
ORDER BY id;
