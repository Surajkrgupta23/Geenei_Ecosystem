-- ============================================================================
-- Services & Price Audit Schema (Idempotent - Safe on MySQL 8.0 & MariaDB)
-- Links to existing `categories` table (`id` INT AUTO_INCREMENT PRIMARY KEY).
-- ============================================================================

-- 1. Services Table (Multiple services per category, platform-fixed pricing)
CREATE TABLE IF NOT EXISTS `services` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `category_id` INT NOT NULL,
    `name` VARCHAR(150) NOT NULL,
    `slug` VARCHAR(170) NOT NULL,
    `description` TEXT NULL,
    `image_url` VARCHAR(255) NULL,
    `base_price` DECIMAL(10, 2) NOT NULL,
    `pricing_type` ENUM('fixed', 'hourly', 'starting_from') NOT NULL DEFAULT 'fixed',
    `tax_percentage` DECIMAL(5, 2) NOT NULL DEFAULT 0.00,
    `duration_minutes` INT NULL,
    `display_order` INT NOT NULL DEFAULT 0,
    `metadata_json` JSON NULL,
    `is_active` TINYINT(1) NOT NULL DEFAULT 1,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    `deleted_at` DATETIME NULL,
    UNIQUE KEY `uq_services_slug` (`slug`),
    INDEX `idx_services_category_active` (`category_id`, `is_active`, `deleted_at`),
    CONSTRAINT `fk_services_category` FOREIGN KEY (`category_id`) REFERENCES `categories` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 2. Service Price Audit Logs (Strictly Append-Only)
CREATE TABLE IF NOT EXISTS `service_price_logs` (
    `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
    `service_id` INT NOT NULL,
    `old_price` DECIMAL(10, 2) NULL,
    `new_price` DECIMAL(10, 2) NOT NULL,
    `change_type` ENUM('created', 'price_increased', 'price_decreased', 'manual_adjustment') NOT NULL,
    `reason` VARCHAR(255) NULL,
    `actor_role` ENUM('admin', 'system') NOT NULL DEFAULT 'system',
    `actor_id` INT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX `idx_price_logs_service_date` (`service_id`, `created_at`),
    CONSTRAINT `fk_price_logs_service` FOREIGN KEY (`service_id`) REFERENCES `services` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- 3. Automatic Audit Triggers (Captures both App-level & Direct DB price changes)
-- Optional session variables supported from backend before INSERT/UPDATE:
--   SET @audit_actor_role = 'admin', @audit_actor_id = 12, @audit_reason = 'Festival surge';

DROP TRIGGER IF EXISTS `trg_services_after_insert_price_log`;
DELIMITER $$
CREATE TRIGGER `trg_services_after_insert_price_log`
AFTER INSERT ON `services`
FOR EACH ROW
BEGIN
    INSERT INTO `service_price_logs` (
        `service_id`, `old_price`, `new_price`, `change_type`, `reason`, `actor_role`, `actor_id`
    ) VALUES (
        NEW.`id`,
        NULL,
        NEW.`base_price`,
        'created',
        COALESCE(@audit_reason, 'Initial service price'),
        COALESCE(@audit_actor_role, 'system'),
        @audit_actor_id
    );
END$$
DELIMITER ;

DROP TRIGGER IF EXISTS `trg_services_after_update_price_log`;
DELIMITER $$
CREATE TRIGGER `trg_services_after_update_price_log`
AFTER UPDATE ON `services`
FOR EACH ROW
BEGIN
    IF OLD.`base_price` <> NEW.`base_price` THEN
        INSERT INTO `service_price_logs` (
            `service_id`, `old_price`, `new_price`, `change_type`, `reason`, `actor_role`, `actor_id`
        ) VALUES (
            NEW.`id`,
            OLD.`base_price`,
            NEW.`base_price`,
            CASE
                WHEN NEW.`base_price` > OLD.`base_price` THEN 'price_increased'
                WHEN NEW.`base_price` < OLD.`base_price` THEN 'price_decreased'
                ELSE 'manual_adjustment'
            END,
            @audit_reason,
            COALESCE(@audit_actor_role, 'system'),
            @audit_actor_id
        );
    END IF;
END$$
DELIMITER ;
