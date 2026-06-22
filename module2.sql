
-- Шифрование паролей в таблице SystemUsers
USE TimeTrack_Meta;

-- Добавляем колонку для зашифрованного пароля
ALTER TABLE SystemUsers
    ADD COLUMN password_encrypted VARBINARY(256) NULL
        COMMENT 'Пароль зашифрован через AES_ENCRYPT',
    ADD COLUMN is_encrypted TINYINT(1) DEFAULT 0
        COMMENT '0 — открытый пароль, 1 — зашифрован';


-- Скрипт шифрования — шифруем все пароли

UPDATE SystemUsers
SET
    password_encrypted = AES_ENCRYPT(password, 'SecretKey_TimeTrack'),
    password           = '***',          -- скрываем открытый текст
    is_encrypted       = 1
WHERE is_encrypted = 0;

-- Проверка после шифрования — пароль скрыт, есть бинарные данные
SELECT 
    id,
    username,
    password           AS password_field,
    password_encrypted AS encrypted_blob,
    is_encrypted,
    db_name
FROM SystemUsers;


-- Скрипт расшифровки — отображаем пароли в открытом виде


SELECT 
    id,
    username,
    CAST(AES_DECRYPT(password_encrypted, 'SecretKey_TimeTrack') AS CHAR) AS decrypted_password,
    db_name,
    created_at
FROM SystemUsers
WHERE is_encrypted = 1;


-- Процедура для удобного просмотра паролей
DROP PROCEDURE IF EXISTS ShowDecryptedPasswords;

DELIMITER $$

CREATE PROCEDURE ShowDecryptedPasswords()
BEGIN
    SELECT 
        id,
        username,
        CAST(
            AES_DECRYPT(password_encrypted, 'SecretKey_TimeTrack')
            AS CHAR
        )                  AS plain_password,
        db_name,
        created_at
    FROM SystemUsers
    WHERE is_encrypted = 1
    ORDER BY id;
END$$

DELIMITER ;

-- Вызов процедуры расшифровки:
CALL ShowDecryptedPasswords();
