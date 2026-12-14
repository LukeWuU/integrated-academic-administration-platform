-- Student Information Management System
-- Application database account and privilege configuration

USE sims;

-- Create a dedicated application account
CREATE USER 'sims_app'@'127.0.0.1'
    IDENTIFIED WITH caching_sha2_password
    BY RANDOM PASSWORD;

-- Grant application data access privileges
GRANT SELECT, INSERT, UPDATE, DELETE
    ON sims.*
    TO 'sims_app'@'127.0.0.1';

-- Display account configuration
SELECT
    User AS username,
    Host AS allowed_host,
    plugin AS authentication_plugin,
    account_locked
FROM mysql.user
WHERE User = 'sims_app'
    AND Host = '127.0.0.1';

-- Display application privileges
SHOW GRANTS FOR 'sims_app'@'127.0.0.1';
