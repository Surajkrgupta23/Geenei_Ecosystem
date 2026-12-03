-- ==============================================================
-- DATABASE SCHEMA: COOPERATIVE CLAP ECOSYSTEM
-- Central Database: cp_clap_db
-- Technology: MySQL 8 / MariaDB (InnoDB, UTF-8 Unicode, UTC)
-- Application Tables: categories, providers, provider_documents, app_settings
-- Note: Master location tables (master_district, master_tehseel, master_block, test2)
-- are pre-existing master data in the database and are NOT modified here.
-- ==============================================================

CREATE DATABASE IF NOT EXISTS `cp_clap_db` CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE `cp_clap_db`;

-- --------------------------------------------------------
-- Table: categories (Master Service Categories)
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `categories` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `name` VARCHAR(100) NOT NULL UNIQUE,
    `icon` VARCHAR(60) NOT NULL DEFAULT 'fa-solid fa-wrench',
    `description` VARCHAR(255) NULL,
    `status` TINYINT(1) NOT NULL DEFAULT 1,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: providers (Service Providers / Seva Sathi - Master Table)
-- Normalized: Documents are separated into transaction table `provider_documents`
-- Location references use foreign key IDs referencing existing master tables
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `providers` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `name` VARCHAR(100) NOT NULL,
    `phone` VARCHAR(25) NOT NULL UNIQUE,
    `email` VARCHAR(100) NOT NULL UNIQUE,
    `password` VARCHAR(255) NOT NULL,
    `category` VARCHAR(255) NOT NULL,
    `experience_years` INT NOT NULL DEFAULT 0,
    `city` VARCHAR(255) NOT NULL,
    `latitude` DECIMAL(10, 8) NULL,
    `longitude` DECIMAL(11, 8) NULL,
    `service_radius` INT NOT NULL DEFAULT 15,
    `profile_photo` VARCHAR(255) NULL,
    `verification_status` ENUM('pending_verification', 'under_review', 'verified', 'rejected') NOT NULL DEFAULT 'pending_verification',
    `rejection_reason` TEXT NULL,
    `is_online` TINYINT(1) NOT NULL DEFAULT 0,
    `auth_token` VARCHAR(255) NULL,
    `token_expires_at` DATETIME NULL,
    `district_id` INT NULL,
    `tehseel_id` INT NULL,
    `block_id` INT NULL,
    `pacs_id` INT NULL,
    `bank_name` VARCHAR(150) NULL,
    `account_holder_name` VARCHAR(150) NULL,
    `account_number` VARCHAR(50) NULL,
    `ifsc_code` VARCHAR(20) NULL,
    `bank_branch` VARCHAR(150) NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX `idx_provider_phone` (`phone`),
    INDEX `idx_provider_email` (`email`),
    INDEX `idx_provider_status` (`verification_status`),
    INDEX `idx_provider_token` (`auth_token`),
    INDEX `idx_provider_district` (`district_id`),
    INDEX `idx_provider_pacs` (`pacs_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: provider_documents (Dynamic KYC Documents: Aadhaar, PAN, etc.)
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `provider_documents` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `provider_id` INT NOT NULL,
    `document_type` VARCHAR(100) NOT NULL,
    `document_number` VARCHAR(100) NOT NULL,
    `file_path` VARCHAR(255) NULL,
    `verification_status` ENUM('pending', 'verified', 'rejected') NOT NULL DEFAULT 'pending',
    `rejection_reason` TEXT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    INDEX `idx_doc_provider_id` (`provider_id`),
    CONSTRAINT `fk_doc_provider` FOREIGN KEY (`provider_id`) REFERENCES `providers` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Table: app_settings (Global App & Portal Settings)
-- --------------------------------------------------------
CREATE TABLE IF NOT EXISTS `app_settings` (
    `setting_key` VARCHAR(100) PRIMARY KEY,
    `setting_value` TEXT NULL,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- --------------------------------------------------------
-- Seed Initial Categories (if table is empty)
-- --------------------------------------------------------
INSERT IGNORE INTO `categories` (`id`, `name`, `icon`, `description`) VALUES
(1, 'Electrician', 'fa-solid fa-bolt', 'Electrical repair, installation & wiring'),
(2, 'Plumber', 'fa-solid fa-faucet-drip', 'Piping, leakages, tap & bathroom fittings'),
(3, 'AC & Appliance Repair', 'fa-solid fa-snowflake', 'AC servicing, refrigerator, washing machine'),
(4, 'Home Cleaning', 'fa-solid fa-broom', 'Deep home cleaning, sofa & kitchen cleaning'),
(5, 'Painter', 'fa-solid fa-paint-roller', 'Interior & exterior wall painting, waterproof'),
(6, 'Carpenter', 'fa-solid fa-hammer', 'Furniture repair, assembly & wooden work'),
(7, 'Salon & Grooming', 'fa-solid fa-scissors', 'Men & women grooming, haircut, massage');

-- --------------------------------------------------------
-- Seed Default App Settings (if empty or updating)
-- --------------------------------------------------------
INSERT INTO `app_settings` (`setting_key`, `setting_value`) VALUES
('app_name', 'Geenei'),
('app_tagline', 'आपका विश्वसनीय सेवा साथी- जो हुकुम, मेरे आका!'),
('app_logo', 'assets/images/app_logo.webp'),
('login_bg_image', 'assets/images/login_bg.webp'),
('register_bg_image', 'assets/images/register_bg.webp'),
('support_helpline', '1800-202-5555'),
('support_email', 'support@geenei.in'),
('support_whatsapp', '+919876543210'),
('support_hours', '24x7 सेवा साथी सहायता')
ON DUPLICATE KEY UPDATE `setting_value` = VALUES(`setting_value`);

-- --------------------------------------------------------
-- Migration: Add PACS & Banking Columns to Existing Providers Table
-- Standard MySQL / MariaDB compatible syntax (No IF NOT EXISTS)
-- --------------------------------------------------------
-- ALTER TABLE `providers`
--   ADD `district_id` INT NULL,
--   ADD `tehseel_id` INT NULL,
--   ADD `block_id` INT NULL,
--   ADD `pacs_id` INT NULL,
--   ADD `bank_name` VARCHAR(150) NULL,
--   ADD `account_holder_name` VARCHAR(150) NULL,
--   ADD `account_number` VARCHAR(50) NULL,
--   ADD `ifsc_code` VARCHAR(20) NULL,
--   ADD `bank_branch` VARCHAR(150) NULL;

-- --------------------------------------------------------
-- Migration: Drop Legacy Document Columns from Providers Table
-- (Documents are now maintained in `provider_documents`)
-- --------------------------------------------------------
-- ALTER TABLE `providers`
--   DROP `id_type`,
--   DROP `id_number`,
--   DROP `id_document`,
--   DROP `id_documents_json`;
