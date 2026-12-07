-- ============================================================================
-- Add `image_url` to `categories` & Map `assets/categories/1.png..8.png`
-- Idempotent - Safe on MySQL 8.0 & MariaDB
-- ============================================================================

SET @col_exists := (
    SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
    WHERE TABLE_SCHEMA = DATABASE()
      AND TABLE_NAME = 'categories'
      AND COLUMN_NAME = 'image_url'
);

SET @sql := IF(@col_exists = 0,
    'ALTER TABLE `categories` ADD COLUMN `image_url` VARCHAR(255) NULL AFTER `icon`',
    'SELECT 1'
);
PREPARE stmt FROM @sql;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;

-- Map existing categories to `assets/categories/*.png`
UPDATE `categories` SET `image_url` = 'assets/categories/3.png' WHERE `id` = 1; -- Electrician
UPDATE `categories` SET `image_url` = 'assets/categories/4.png' WHERE `id` = 2; -- Plumber
UPDATE `categories` SET `image_url` = 'assets/categories/1.png' WHERE `id` = 3; -- AC & Appliance Repair
UPDATE `categories` SET `image_url` = 'assets/categories/8.png' WHERE `id` = 4; -- Home Cleaning
UPDATE `categories` SET `image_url` = 'assets/categories/6.png' WHERE `id` = 5; -- Painter
UPDATE `categories` SET `image_url` = 'assets/categories/5.png' WHERE `id` = 6; -- Carpenter
UPDATE `categories` SET `image_url` = 'assets/categories/2.png' WHERE `id` = 7; -- Salon & Grooming

-- Optional: Pest Control Service (`7.png`) if needed as a category
-- INSERT IGNORE INTO `categories` (`name`, `icon`, `image_url`, `description`, `status`)
-- VALUES ('Pest Control Service', '🛡️', 'assets/categories/7.png', 'Termite, cockroach & general pest control', 1);
