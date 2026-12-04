-- ============================================================================
-- Geenei Customer App & Services - Complete Live Database SQL
-- Run ONCE in Live phpMyAdmin (Idempotent - Safe on MySQL 8.0 & MariaDB)
-- ============================================================================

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

CREATE TABLE IF NOT EXISTS `customers` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `name` VARCHAR(120) NOT NULL,
    `phone` VARCHAR(20) NOT NULL,
    `email` VARCHAR(150) NULL,
    `password_hash` VARCHAR(255) NOT NULL,
    `default_address` TEXT NULL,
    `latitude` DECIMAL(10, 7) NULL,
    `longitude` DECIMAL(10, 7) NULL,
    `is_active` TINYINT(1) NOT NULL DEFAULT 1,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY `uq_customers_phone` (`phone`),
    INDEX `idx_customers_email` (`email`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `customer_addresses` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `customer_id` INT NOT NULL,
    `label` VARCHAR(40) NOT NULL DEFAULT 'Home',
    `full_address` TEXT NOT NULL,
    `latitude` DECIMAL(10, 7) NOT NULL,
    `longitude` DECIMAL(10, 7) NOT NULL,
    `is_default` TINYINT(1) NOT NULL DEFAULT 0,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX `idx_cust_addr_customer` (`customer_id`),
    CONSTRAINT `fk_cust_addr_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `bookings` (
    `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
    `booking_code` VARCHAR(24) NOT NULL,
    `customer_id` INT NOT NULL,
    `provider_id` INT NULL,
    `category_id` INT NOT NULL,
    `status` ENUM('pending_assign', 'assigned', 'accepted', 'on_the_way', 'arrived', 'in_progress', 'completed', 'cancelled') NOT NULL DEFAULT 'pending_assign',
    `scheduled_date` DATE NOT NULL,
    `slot_hour` TINYINT NOT NULL,
    `service_address` TEXT NOT NULL,
    `latitude` DECIMAL(10, 7) NOT NULL,
    `longitude` DECIMAL(10, 7) NOT NULL,
    `subtotal` DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    `tax_amount` DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    `total_amount` DECIMAL(10, 2) NOT NULL DEFAULT 0.00,
    `start_otp` VARCHAR(4) NOT NULL,
    `payment_method` ENUM('cash', 'upi') NOT NULL DEFAULT 'cash',
    `payment_status` ENUM('pending', 'paid') NOT NULL DEFAULT 'pending',
    `eta_minutes` INT NULL,
    `provider_lat` DECIMAL(10, 7) NULL,
    `provider_lng` DECIMAL(10, 7) NULL,
    `started_at` DATETIME NULL,
    `completed_at` DATETIME NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
    UNIQUE KEY `uq_booking_code` (`booking_code`),
    INDEX `idx_bookings_customer` (`customer_id`, `status`),
    INDEX `idx_bookings_provider_slot` (`provider_id`, `scheduled_date`, `slot_hour`, `status`),
    CONSTRAINT `fk_bookings_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`) ON DELETE RESTRICT,
    CONSTRAINT `fk_bookings_provider` FOREIGN KEY (`provider_id`) REFERENCES `providers` (`id`) ON DELETE SET NULL,
    CONSTRAINT `fk_bookings_category` FOREIGN KEY (`category_id`) REFERENCES `categories` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `booking_items` (
    `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
    `booking_id` BIGINT NOT NULL,
    `service_id` INT NOT NULL,
    `service_name_snapshot` VARCHAR(150) NOT NULL,
    `unit_price_snapshot` DECIMAL(10, 2) NOT NULL,
    `tax_percentage_snapshot` DECIMAL(5, 2) NOT NULL DEFAULT 0.00,
    `quantity` INT NOT NULL DEFAULT 1,
    `line_total` DECIMAL(10, 2) NOT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    INDEX `idx_booking_items_booking` (`booking_id`),
    CONSTRAINT `fk_booking_items_booking` FOREIGN KEY (`booking_id`) REFERENCES `bookings` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_booking_items_service` FOREIGN KEY (`service_id`) REFERENCES `services` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `provider_reviews` (
    `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
    `booking_id` BIGINT NOT NULL,
    `customer_id` INT NOT NULL,
    `provider_id` INT NOT NULL,
    `rating` TINYINT NOT NULL,
    `comment` TEXT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY `uq_review_booking` (`booking_id`),
    INDEX `idx_reviews_provider` (`provider_id`),
    CONSTRAINT `fk_reviews_booking` FOREIGN KEY (`booking_id`) REFERENCES `bookings` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_reviews_customer` FOREIGN KEY (`customer_id`) REFERENCES `customers` (`id`) ON DELETE RESTRICT,
    CONSTRAINT `fk_reviews_provider` FOREIGN KEY (`provider_id`) REFERENCES `providers` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `commission_ledger` (
    `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
    `booking_id` BIGINT NOT NULL,
    `provider_id` INT NOT NULL,
    `gross_amount` DECIMAL(10, 2) NOT NULL,
    `platform_fee` DECIMAL(10, 2) NOT NULL,
    `provider_earning` DECIMAL(10, 2) NOT NULL,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    UNIQUE KEY `uq_ledger_booking` (`booking_id`),
    INDEX `idx_ledger_provider` (`provider_id`),
    CONSTRAINT `fk_ledger_booking` FOREIGN KEY (`booking_id`) REFERENCES `bookings` (`id`) ON DELETE CASCADE,
    CONSTRAINT `fk_ledger_provider` FOREIGN KEY (`provider_id`) REFERENCES `providers` (`id`) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS `app_banners` (
    `id` INT AUTO_INCREMENT PRIMARY KEY,
    `title` VARCHAR(255) NOT NULL,
    `cta_text` VARCHAR(60) NOT NULL DEFAULT 'अभी बुक करें →',
    `image_url` VARCHAR(255) NULL,
    `bg_color_start` VARCHAR(10) NOT NULL DEFAULT '#1E3A8A',
    `bg_color_end` VARCHAR(10) NOT NULL DEFAULT '#2563EB',
    `display_order` INT NOT NULL DEFAULT 0,
    `is_active` TINYINT(1) NOT NULL DEFAULT 1,
    `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

INSERT INTO `app_banners` (`title`, `cta_text`, `image_url`, `bg_color_start`, `bg_color_end`, `display_order`, `is_active`)
SELECT * FROM (
    SELECT 'अब हर काम के लिए विश्वसनीय और प्रशिक्षित कामगार, एक ही प्लेटफॉर्म पर!' AS title, 'अभी बुक करें →' AS cta_text, NULL AS image_url, '#1E3A8A' AS bg_color_start, '#2563EB' AS bg_color_end, 1 AS display_order, 1 AS is_active
    UNION ALL
    SELECT 'AC सर्विस, प्लंबर और इलेक्ट्रीशियन — 60 मिनट में आपके घर पर!', 'सेवा चुनें →', NULL, '#EA580C', '#FF5E00', 2, 1
    UNION ALL
    SELECT '100% वेरिफाइड पार्टनर्स और पारदर्शी रेट कार्ड — कोई छिपा शुल्क नहीं!', 'रेट कार्ड देखें →', NULL, '#0F766E', '#14B8A6', 3, 1
) AS tmp
WHERE NOT EXISTS (SELECT 1 FROM `app_banners` LIMIT 1);

INSERT IGNORE INTO `services` (`category_id`, `name`, `slug`, `description`, `base_price`, `pricing_type`, `tax_percentage`, `duration_minutes`, `display_order`, `is_active`) VALUES
(1, 'Fan Installation / Replacement', 'fan-installation-replacement', 'Ceiling or wall fan installation and testing', 249.00, 'fixed', 18.00, 30, 1, 1),
(1, 'Switchboard & Socket Repair', 'switchboard-socket-repair', 'Repair or replace faulty switches and sockets', 199.00, 'starting_from', 18.00, 30, 2, 1),
(1, 'MCB & Fuse Box Inspection', 'mcb-fuse-box-inspection', 'Full circuit breaker check and tripping fix', 299.00, 'fixed', 18.00, 45, 3, 1),
(2, 'Tap & Mixer Repair / Replace', 'tap-mixer-repair-replace', 'Fix leaking taps or install new basin mixer', 199.00, 'fixed', 18.00, 30, 1, 1),
(2, 'Sink & Drain Blockage Removal', 'sink-drain-blockage-removal', 'Unclog kitchen or bathroom drain pipe', 349.00, 'starting_from', 18.00, 45, 2, 1),
(3, 'Split AC Foam-Jet Service', 'split-ac-foam-jet-service', 'Deep indoor & outdoor unit cleaning with foam jet', 599.00, 'fixed', 18.00, 60, 1, 1),
(3, 'AC Gas Refill & Leak Check', 'ac-gas-refill-leak-check', 'Complete refrigerant top-up with pressure test', 2499.00, 'starting_from', 18.00, 90, 2, 1),
(4, 'Full Home Deep Cleaning (1 BHK)', 'full-home-deep-cleaning-1bhk', 'Floor scrubbing, kitchen, bathroom & dusting', 2999.00, 'fixed', 18.00, 240, 1, 1),
(4, 'Bathroom Deep Cleaning', 'bathroom-deep-cleaning', 'Tile descaling, stain removal & sanitization', 499.00, 'fixed', 18.00, 60, 2, 1),
(5, 'Room Wall Painting (Per Sq Ft)', 'room-wall-painting-per-sqft', 'Interior emulsion painting with putty touch-up', 18.00, 'starting_from', 18.00, 120, 1, 1),
(6, 'Door Lock & Hinge Repair', 'door-lock-hinge-repair', 'Fix jammed doors, hinges, or install new lock', 299.00, 'fixed', 18.00, 45, 1, 1),
(7, 'Men Haircut & Beard Grooming', 'men-haircut-beard-grooming', 'At-home haircut, beard trim & styling', 299.00, 'fixed', 18.00, 45, 1, 1),
(8, 'RO Complete Service & Filter Check', 'ro-complete-service-filter-check', 'Membrane, sediment & carbon filter cleaning', 449.00, 'fixed', 18.00, 45, 1, 1);
