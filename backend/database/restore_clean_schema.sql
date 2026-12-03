-- ==============================================================
-- RESTORE ORIGINAL PROVIDERS TABLE SCHEMA & ENUM
-- Compatible with all MySQL (5.7+, 8.0+) & MariaDB versions
-- ==============================================================

USE `cp_clap_db`;

-- 1. किसी भी अमान्य स्टेटस को पहले 'pending_verification' पर रीसेट करें
UPDATE `providers` 
SET `verification_status` = 'pending_verification' 
WHERE `verification_status` NOT IN ('pending_verification', 'under_review', 'verified', 'rejected') 
   OR `verification_status` IS NULL;

-- 2. अनचाहे इंटरव्यू कॉलम्स को ड्रॉप (डिलीट) करें
ALTER TABLE `providers` 
  DROP COLUMN `interview_date`,
  DROP COLUMN `interview_time`,
  DROP COLUMN `interview_location`,
  DROP COLUMN `interview_notes`,
  DROP COLUMN `pacs_status`;

-- 3. verification_status कॉलम को पुनः ओरिजिनल ENUM में रीस्टोर करें
ALTER TABLE `providers` 
  MODIFY COLUMN `verification_status` ENUM('pending_verification', 'under_review', 'verified', 'rejected') NOT NULL DEFAULT 'pending_verification';
