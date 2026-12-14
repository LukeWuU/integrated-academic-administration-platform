-- Student Information Management System
-- Database initialization

CREATE DATABASE IF NOT EXISTS sims
    DEFAULT CHARACTER SET utf8mb4
    DEFAULT COLLATE utf8mb4_0900_ai_ci;

USE sims;

SELECT
    DATABASE() AS database_name,
    VERSION() AS server_version,
    @@character_set_database AS character_set,
    @@collation_database AS collation,
    @@default_storage_engine AS default_storage_engine;
