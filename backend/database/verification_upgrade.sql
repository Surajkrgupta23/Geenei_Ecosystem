-- ============================================================================
-- Complete Live Database Upgrade (Idempotent - Safe on MySQL 8.0 & MariaDB)
-- Includes:
--   A. Missing Registration Fields on `providers` (GPS, Radius, Street, Pincode, Declaration)
--   B. Multi-Step 3NF Verification Tables (`provider_verification_requests`, `provider_verification_logs`)
--   C. `provider_documents` Reviewer Audit Columns + `app_settings` + Attempt #1 Backfill
-- Run manually in phpMyAdmin or MySQL CLI on live server (`cp_clap_db`).
-- ============================================================================

-- 1. Create parent table: provider_verification_requests (Max 3 Attempts per Provider)
CREATE TABLE IF NOT EXISTS `provider_verification_requests` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `provider_id` INT NOT NULL,
    `attempt_no` TINYINT NOT NULL DEFAULT 1,
    `status` ENUM('pending_verification', 'under_review', 'verified', 'rejected', 'cancelled') NOT NULL DEFAULT 'pending_verification',
    `current_step` TINYINT NOT NULL DEFAULT 1,
    `final_remarks` TEXT NULL,
    `submitted_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `completed_at` DATETIME NULL,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY `uq_provider_attempt` (`provider_id`, `attempt_no`),
    INDEX `idx_req_provider` (`provider_id`),
    INDEX `idx_req_status` (`status`),
    CONSTRAINT `fk_verif_req_provider` FOREIGN KEY (`provider_id`) REFERENCES `providers` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. Create child audit table: provider_verification_logs (Append-only, 3NF)
CREATE TABLE IF NOT EXISTS `provider_verification_logs` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `request_id` INT NOT NULL,
    `provider_id` INT NOT NULL,
    `step_level` TINYINT NOT NULL DEFAULT 0,
    `action` ENUM('submitted', 'doc_verified', 'doc_rejected', 'approved', 'rejected', 'overridden', 'reapplied') NOT NULL,
    `from_status` VARCHAR(40) NULL,
    `to_status` VARCHAR(40) NOT NULL,
    `actor_role` ENUM('provider', 'pacs', 'admin', 'system') NOT NULL,
    `actor_id` INT NULL,
    `remarks` TEXT NULL,
    `metadata_json` JSON NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX `idx_log_request_step` (`request_id`, `step_level`, `id`),
    INDEX `idx_log_provider_time` (`provider_id`, `created_at`),
    CONSTRAINT `fk_verif_log_request` FOREIGN KEY (`request_id`) REFERENCES `provider_verification_requests` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_verif_log_provider` FOREIGN KEY (`provider_id`) REFERENCES `providers` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. Safely widen `providers.city` so long addresses never fail/truncate
ALTER TABLE `providers` MODIFY COLUMN `city` VARCHAR(255) NOT NULL;

-- 4. Conditionally add missing Registration & Verification columns on `providers`
SET @db := DATABASE();

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='providers' AND COLUMN_NAME='street_address')=0, 'ALTER TABLE `providers` ADD COLUMN `street_address` VARCHAR(255) NULL AFTER `city`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='providers' AND COLUMN_NAME='pincode')=0, 'ALTER TABLE `providers` ADD COLUMN `pincode` VARCHAR(10) NULL AFTER `street_address`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='providers' AND COLUMN_NAME='latitude')=0, 'ALTER TABLE `providers` ADD COLUMN `latitude` DECIMAL(10, 8) NULL AFTER `pincode`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='providers' AND COLUMN_NAME='longitude')=0, 'ALTER TABLE `providers` ADD COLUMN `longitude` DECIMAL(11, 8) NULL AFTER `latitude`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='providers' AND COLUMN_NAME='service_radius')=0, 'ALTER TABLE `providers` ADD COLUMN `service_radius` INT NOT NULL DEFAULT 15 AFTER `longitude`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='providers' AND COLUMN_NAME='active_request_id')=0, 'ALTER TABLE `providers` ADD COLUMN `active_request_id` INT NULL AFTER `verification_status`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='providers' AND COLUMN_NAME='attempt_count')=0, 'ALTER TABLE `providers` ADD COLUMN `attempt_count` TINYINT NOT NULL DEFAULT 1 AFTER `active_request_id`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='providers' AND COLUMN_NAME='declaration_accepted')=0, 'ALTER TABLE `providers` ADD COLUMN `declaration_accepted` TINYINT(1) NOT NULL DEFAULT 0 AFTER `bank_branch`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='providers' AND COLUMN_NAME='declaration_accepted_at')=0, 'ALTER TABLE `providers` ADD COLUMN `declaration_accepted_at` DATETIME NULL AFTER `declaration_accepted`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.STATISTICS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='providers' AND INDEX_NAME='idx_provider_pincode')=0, 'ALTER TABLE `providers` ADD INDEX `idx_provider_pincode` (`pincode`)', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.STATISTICS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='providers' AND INDEX_NAME='idx_provider_active_req')=0, 'ALTER TABLE `providers` ADD INDEX `idx_provider_active_req` (`active_request_id`)', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 5. Conditionally add audit/request columns on `provider_documents`
SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='provider_documents' AND COLUMN_NAME='request_id')=0, 'ALTER TABLE `provider_documents` ADD COLUMN `request_id` INT NULL AFTER `provider_id`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='provider_documents' AND COLUMN_NAME='verified_by_role')=0, 'ALTER TABLE `provider_documents` ADD COLUMN `verified_by_role` ENUM(\'pacs\', \'admin\') NULL AFTER `rejection_reason`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='provider_documents' AND COLUMN_NAME='verified_by_id')=0, 'ALTER TABLE `provider_documents` ADD COLUMN `verified_by_id` INT NULL AFTER `verified_by_role`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='provider_documents' AND COLUMN_NAME='verified_at')=0, 'ALTER TABLE `provider_documents` ADD COLUMN `verified_at` DATETIME NULL AFTER `verified_by_id`', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

SET @sql := IF((SELECT COUNT(*) FROM INFORMATION_SCHEMA.STATISTICS WHERE TABLE_SCHEMA=@db AND TABLE_NAME='provider_documents' AND INDEX_NAME='idx_doc_request_id')=0, 'ALTER TABLE `provider_documents` ADD INDEX `idx_doc_request_id` (`request_id`)', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 6. System-wide attempt limit setting
INSERT INTO `app_settings` (`setting_key`, `setting_value`) VALUES
('max_verification_attempts', '3')
ON DUPLICATE KEY UPDATE `setting_value` = VALUES(`setting_value`);

-- 7. Backfill Attempt #1 verification requests & initial audit logs for existing providers
INSERT IGNORE INTO `provider_verification_requests`
    (`provider_id`, `attempt_no`, `status`, `current_step`, `final_remarks`, `submitted_at`, `completed_at`)
SELECT
    p.`id`,
    1,
    CASE
        WHEN p.`verification_status` IN ('pending_verification', 'under_review', 'verified', 'rejected') THEN p.`verification_status`
        ELSE 'pending_verification'
    END,
    CASE
        WHEN p.`verification_status` = 'under_review' THEN 2
        WHEN p.`verification_status` IN ('verified', 'rejected') THEN 0
        ELSE 1
    END,
    p.`rejection_reason`,
    p.`created_at`,
    CASE WHEN p.`verification_status` IN ('verified', 'rejected') THEN p.`updated_at` ELSE NULL END
FROM `providers` p
LEFT JOIN `provider_verification_requests` r ON r.`provider_id` = p.`id` AND r.`attempt_no` = 1
WHERE r.`id` IS NULL;

UPDATE `providers` p
JOIN `provider_verification_requests` r ON r.`provider_id` = p.`id` AND r.`attempt_no` = 1
SET p.`active_request_id` = r.`id`,
    p.`attempt_count` = 1
WHERE p.`active_request_id` IS NULL;

UPDATE `provider_documents` d
JOIN `providers` p ON p.`id` = d.`provider_id`
SET d.`request_id` = p.`active_request_id`
WHERE d.`request_id` IS NULL AND p.`active_request_id` IS NOT NULL;

INSERT INTO `provider_verification_logs`
    (`request_id`, `provider_id`, `step_level`, `action`, `from_status`, `to_status`, `actor_role`, `actor_id`, `remarks`, `created_at`)
SELECT
    r.`id`,
    p.`id`,
    CASE
        WHEN p.`verification_status` = 'under_review' THEN 1
        WHEN p.`verification_status` IN ('verified', 'rejected') THEN 2
        ELSE 0
    END,
    CASE
        WHEN p.`verification_status` = 'verified' THEN 'approved'
        WHEN p.`verification_status` = 'rejected' THEN 'rejected'
        WHEN p.`verification_status` = 'under_review' THEN 'approved'
        ELSE 'submitted'
    END,
    NULL,
    r.`status`,
    CASE
        WHEN p.`verification_status` = 'under_review' THEN 'pacs'
        WHEN p.`verification_status` IN ('verified', 'rejected') THEN 'admin'
        ELSE 'provider'
    END,
    CASE
        WHEN p.`verification_status` = 'under_review' THEN p.`pacs_id`
        WHEN p.`verification_status` IN ('verified', 'rejected') THEN NULL
        ELSE p.`id`
    END,
    COALESCE(p.`rejection_reason`, 'Backfilled existing registration status'),
    p.`created_at`
FROM `providers` p
JOIN `provider_verification_requests` r ON r.`provider_id` = p.`id` AND r.`attempt_no` = 1
LEFT JOIN `provider_verification_logs` l ON l.`request_id` = r.`id`
WHERE l.`id` IS NULL;
