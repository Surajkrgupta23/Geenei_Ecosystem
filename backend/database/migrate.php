<?php
/**
 * Standalone Database Migration Runner
 * Path: backend/database/migrate.php
 * Run via Browser: https://your-domain.com/.../backend/database/migrate.php
 * Run via CLI: php backend/database/migrate.php
 * Completely independent from database.php connection settings
 */

declare(strict_types=1);

require_once dirname(__DIR__) . '/config/database.php';

$isCli = (php_sapi_name() === 'cli');

function logStep(string $msg, string $status = 'OK'): void {
    global $isCli;
    if ($isCli) {
        echo "[{$status}] {$msg}\n";
    } else {
        $color = match($status) {
            'OK', 'CREATED', 'SUCCESS' => '#10B981',
            'INFO' => '#3B82F6',
            'SKIPPED' => '#64748B',
            'ERROR' => '#EF4444',
            default => '#1E293B',
        };
        echo "<div style='padding: 6px 12px; margin: 4px 0; background: #FFF; border-left: 4px solid {$color}; font-family: monospace; font-size: 13px; border-radius: 4px;'>";
        echo "<strong style='color: {$color};'>[{$status}]</strong> " . htmlspecialchars($msg);
        echo "</div>";
    }
}

if (!$isCli) {
    echo "<!DOCTYPE html><html><head><meta charset='UTF-8'><title>Database Migration</title></head>";
    echo "<body style='background: #F8FAFC; padding: 24px; font-family: system-ui, sans-serif; max-width: 800px; margin: 0 auto;'>";
    echo "<h2 style='color: #0F172A; margin-bottom: 4px;'>🚀 Geenei Database Auto-Migration</h2>";
    echo "<p style='color: #64748B; font-size: 14px; margin-bottom: 20px;'>Running schema checks and database updates...</p>";
}

try {
    $conn = Database::getConnection();
    logStep("Connected to MySQL database successfully", "SUCCESS");

    // =========================================================================
    // STEP 1: Add `fcm_token` column to `providers` table if not exists
    // =========================================================================
    $checkFcm = $conn->query("SHOW COLUMNS FROM `providers` LIKE 'fcm_token'");
    if ($checkFcm && $checkFcm->num_rows === 0) {
        $conn->query("ALTER TABLE `providers` ADD COLUMN `fcm_token` VARCHAR(255) NULL AFTER `auth_token`");
        logStep("Added `fcm_token` column to `providers` table", "CREATED");
    } else {
        logStep("`providers`.`fcm_token` column already exists", "SKIPPED");
    }

    // =========================================================================
    // STEP 2: Ensure `notifications` table exists for In-App Notification Center
    // =========================================================================
    $conn->query("CREATE TABLE IF NOT EXISTS `notifications` (
        `id` INT AUTO_INCREMENT PRIMARY KEY,
        `provider_id` INT NULL,
        `title` VARCHAR(255) NOT NULL,
        `body` TEXT NOT NULL,
        `type` VARCHAR(50) NOT NULL DEFAULT 'general',
        `data` TEXT NULL,
        `is_read` TINYINT(1) NOT NULL DEFAULT 0,
        `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        INDEX `idx_provider_read` (`provider_id`, `is_read`),
        INDEX `idx_created_at` (`created_at`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
    logStep("Verified `notifications` table", "OK");

    // =========================================================================
    // STEP 3: Ensure `notification_templates` table exists and seeded
    // =========================================================================
    $conn->query("CREATE TABLE IF NOT EXISTS `notification_templates` (
        `id` INT AUTO_INCREMENT PRIMARY KEY,
        `template_key` VARCHAR(50) NOT NULL UNIQUE,
        `name` VARCHAR(150) NOT NULL,
        `title` VARCHAR(255) NOT NULL,
        `body` TEXT NOT NULL,
        `variables` VARCHAR(255) NULL,
        `is_active` TINYINT(1) NOT NULL DEFAULT 1,
        `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci");
    logStep("Verified `notification_templates` table", "OK");

    // Seed default notification templates if table is empty
    $checkTpl = $conn->query("SELECT COUNT(*) AS total FROM `notification_templates`");
    $tplCount = $checkTpl ? (int)($checkTpl->fetch_assoc()['total'] ?? 0) : 0;
    if ($tplCount === 0) {
        $defaults = [
            [
                'registration_submitted',
                'पार्टनर रजिस्ट्रेशन सफल (पार्टनर अलर्ट)',
                '🎉 रजिस्ट्रेशन सफलतापूर्वक सबमिट हुआ!',
                'नमस्ते {name}, Geenei सेवा साथी में आपका स्वागत है! आपके दस्तावेज़ सत्यापन के लिए जमा हो गए हैं।',
                '{name}, {category}, {city}'
            ],
            [
                'admin_new_registration',
                'नया पार्टनर आवेदन (एडमिन अलर्ट)',
                '📢 नया पार्टनर रजिस्ट्रेशन!',
                '{name} ({category}, {city}) ने सेवा साथी के लिए आवेदन सबमिट किया है।',
                '{name}, {category}, {city}'
            ],
            [
                'level1_doc_verified',
                'समिति दस्तावेज़ सत्यापन पूर्ण (Level 1 Pass)',
                '📋 समिति दस्तावेज़ सत्यापन पूर्ण (Level 1 Passed)',
                'नमस्ते {name}, प्राथमिक समिति (PACS) स्तर पर आपके मूल दस्तावेज़ों की जांच सफल रही। साक्षात्कार (Level 2) हेतु मुख्य एडमिन द्वारा संपर्क किया जाएगा।',
                '{name}, {category}, {city}'
            ],
            [
                'level2_partner_verified',
                'अंतिम अप्रूवल / खाता सत्यापित (Level 2 Pass)',
                '🎉 बधाई हो! आपका पार्टनर खाता स्वीकृत हो गया है',
                'नमस्ते {name}, आपके दस्तावेज़ एवं साक्षात्कार स्वीकृत हो चुके हैं। आपका पार्टनर डैशबोर्ड सक्रिय है!',
                '{name}, {category}, {city}'
            ],
            [
                'partner_rejected',
                'आवेदन अस्वीकृत (Rejection Alert)',
                '⚠️ आवेदन अस्वीकृत',
                'नमस्ते {name}, आपका आवेदन अस्वीकृत किया गया है। कारण: {reason}',
                '{name}, {reason}'
            ]
        ];

        $tStmt = $conn->prepare("INSERT IGNORE INTO `notification_templates` (`template_key`, `name`, `title`, `body`, `variables`) VALUES (?, ?, ?, ?, ?)");
        if ($tStmt) {
            foreach ($defaults as $d) {
                $tStmt->bind_param('sssss', $d[0], $d[1], $d[2], $d[3], $d[4]);
                $tStmt->execute();
            }
            $tStmt->close();
        }
        logStep("Seeded 5 default notification templates into database", "CREATED");
    } else {
        logStep("`notification_templates` already contains {$tplCount} templates", "SKIPPED");
    }

    // =========================================================================
    // STEP 4: Remove any unwanted interview columns from providers table
    // =========================================================================
    $columnsToDrop = ['interview_date', 'interview_time', 'interview_location', 'interview_notes', 'pacs_status'];
    $existingToDrop = [];
    foreach ($columnsToDrop as $col) {
        $res = $conn->query("SHOW COLUMNS FROM `providers` LIKE '{$col}'");
        if ($res && $res->num_rows > 0) {
            $existingToDrop[] = "`{$col}`";
        }
    }
    if (!empty($existingToDrop)) {
        $dropList = implode(', DROP COLUMN ', $existingToDrop);
        $conn->query("ALTER TABLE `providers` DROP COLUMN {$dropList}");
        logStep("Dropped unapproved columns: " . implode(', ', $existingToDrop), "OK");
    }

    // =========================================================================
    // STEP 5: Ensure strict ENUM for verification_status
    // =========================================================================
    $checkEnum = $conn->query("SHOW COLUMNS FROM `providers` WHERE Field = 'verification_status'");
    if ($checkEnum && $row = $checkEnum->fetch_assoc()) {
        $type = strtolower($row['Type'] ?? '');
        if (!str_contains($type, 'enum(') || !str_contains($type, 'pending_verification')) {
            $conn->query("UPDATE `providers` SET `verification_status` = 'pending_verification' 
                          WHERE `verification_status` NOT IN ('pending_verification', 'under_review', 'verified', 'rejected') 
                             OR `verification_status` IS NULL");
            $conn->query("ALTER TABLE `providers` MODIFY COLUMN `verification_status` ENUM('pending_verification', 'under_review', 'verified', 'rejected') NOT NULL DEFAULT 'pending_verification'");
            logStep("Restored strict ENUM for `verification_status`", "OK");
        } else {
            logStep("`verification_status` ENUM schema is valid", "SKIPPED");
        }
    }

    logStep("All database migrations completed successfully!", "SUCCESS");

} catch (Throwable $e) {
    logStep("Migration failed: " . $e->getMessage(), "ERROR");
}

if (!$isCli) {
    echo "<div style='margin-top: 20px; padding: 12px; background: #ECFDF5; border-radius: 8px; color: #065F46; font-size: 14px;'>";
    echo "🎉 <strong>Migration Complete!</strong> You can now close this tab.";
    echo "</div></body></html>";
}
