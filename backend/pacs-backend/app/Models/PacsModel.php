<?php
/**
 * PACS Data Model
 * Handles PACS Society Authentication & Society-scoped Provider Dashboard Queries
 * Uses Shared MySQLi Connection from backend/config/database.php
 */

declare(strict_types=1);

require_once __DIR__ . '/../../../config/database.php';

class PacsModel {
    private mysqli $db;

    public function __construct() {
        $this->db = Database::getConnection();
    }

    /**
     * Verify password against stored value (supports bcrypt hashes and legacy plaintext/default '123456')
     */
    private function verifySocietyPassword(string $inputPassword, ?string $storedPassword): bool {
        $stored = trim((string)($storedPassword ?? ''));
        if ($stored === '') {
            return $inputPassword === '123456';
        }
        if (str_starts_with($stored, '$2y$') || str_starts_with($stored, '$2a$') || str_starts_with($stored, '$argon2')) {
            return password_verify($inputPassword, $stored);
        }
        return hash_equals($stored, $inputPassword);
    }

    /**
     * Authenticate PACS Society by ID and Password
     */
    public function authenticateSociety(int $societyId, string $password): ?array {
        $stmt = $this->db->prepare(
            "SELECT sno AS id, col4 AS name, col2 AS district_id, col5 AS tehseel_id, col6 AS block_id, 
                    col31 AS sachiv_name, col32 AS contact_no, password 
             FROM test2 
             WHERE sno = ? LIMIT 1"
        );
        $stmt->bind_param("i", $societyId);
        $stmt->execute();
        $result = $stmt->get_result();
        $society = $result->fetch_assoc();
        $stmt->close();

        if (!$society) {
            return null;
        }

        if ($this->verifySocietyPassword($password, $society['password'] ?? null)) {
            unset($society['password']);
            return $society;
        }

        return null;
    }

    /**
     * Change PACS Society Password in test2
     */
    public function changeSocietyPassword(int $societyId, string $currentPassword, string $newPassword): array {
        $stmt = $this->db->prepare("SELECT sno, password FROM test2 WHERE sno = ? LIMIT 1");
        $stmt->bind_param("i", $societyId);
        $stmt->execute();
        $result = $stmt->get_result();
        $society = $result->fetch_assoc();
        $stmt->close();

        if (!$society) {
            return ['ok' => false, 'status' => 404, 'message' => 'समिति रिकॉर्ड नहीं मिला'];
        }

        if (!$this->verifySocietyPassword($currentPassword, $society['password'] ?? null)) {
            return ['ok' => false, 'status' => 401, 'message' => 'वर्तमान (पुराना) पासवर्ड गलत है'];
        }

        $hashed = password_hash($newPassword, PASSWORD_DEFAULT);
        $upd = $this->db->prepare("UPDATE test2 SET password = ? WHERE sno = ?");
        $upd->bind_param("si", $hashed, $societyId);
        $success = $upd->execute();
        $upd->close();

        if (!$success) {
            return ['ok' => false, 'status' => 500, 'message' => 'पासवर्ड अपडेट करने में त्रुटि हुई'];
        }

        return ['ok' => true, 'status' => 200, 'message' => 'पासवर्ड सफलतापूर्वक बदल दिया गया!'];
    }

    /**
     * Get PACS Dashboard Stats, Society Details and Provider List
     */
    public function getDashboard(?int $pacsId = null): array {
        $whereClause = "";
        $params = [];
        $types = "";

        if ($pacsId !== null && $pacsId > 0) {
            $whereClause = "WHERE pacs_id = ?";
            $params[] = $pacsId;
            $types = "i";
        }

        // 1. Metrics query
        $metricsSql = "SELECT 
            COUNT(*) AS total_providers,
            SUM(CASE WHEN DATE(created_at) = CURDATE() THEN 1 ELSE 0 END) AS todays_providers,
            SUM(CASE WHEN verification_status = 'verified' THEN 1 ELSE 0 END) AS verified_providers,
            SUM(CASE WHEN verification_status = 'under_review' THEN 1 ELSE 0 END) AS interview_providers,
            SUM(CASE WHEN verification_status = 'pending_verification' OR verification_status = 'pending' THEN 1 ELSE 0 END) AS pending_providers,
            SUM(CASE WHEN verification_status = 'rejected' THEN 1 ELSE 0 END) AS rejected_providers
        FROM providers $whereClause";

        if (!empty($params)) {
            $stmt = $this->db->prepare($metricsSql);
            $stmt->bind_param($types, ...$params);
            $stmt->execute();
            $res = $stmt->get_result();
            $metrics = $res->fetch_assoc() ?: [];
            $stmt->close();
        } else {
            $res = $this->db->query($metricsSql);
            $metrics = $res ? ($res->fetch_assoc() ?: []) : [];
        }

        $metrics['total_providers']     = (int)($metrics['total_providers'] ?? 0);
        $metrics['todays_providers']    = (int)($metrics['todays_providers'] ?? 0);
        $metrics['verified_providers']  = (int)($metrics['verified_providers'] ?? 0);
        $metrics['interview_providers'] = (int)($metrics['interview_providers'] ?? 0);
        $metrics['pending_providers']   = (int)($metrics['pending_providers'] ?? 0);
        $metrics['rejected_providers']  = (int)($metrics['rejected_providers'] ?? 0);
        $metrics['total_bookings']     = 0;
        $metrics['society_commission'] = '₹0.00';

        // 2. Providers list
        $fields = "id, name, phone, email, category, city, profile_photo, district_name, tehseel_name, block_name, pacs_id, pacs_name, verification_status, rejection_reason, created_at";
        $listSql = "SELECT {$fields} FROM providers $whereClause ORDER BY id DESC LIMIT 100";

        if (!empty($params)) {
            $stmt = $this->db->prepare($listSql);
            $stmt->bind_param($types, ...$params);
            $stmt->execute();
            $res = $stmt->get_result();
            $providers = $res->fetch_all(MYSQLI_ASSOC);
            $stmt->close();
        } else {
            $res = $this->db->query($listSql);
            $providers = $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
        }

        // Attach documents if any
        if (!empty($providers)) {
            $ids = array_column($providers, 'id');
            $idList = implode(',', array_map('intval', $ids));
            $docRes = $this->db->query("SELECT * FROM provider_documents WHERE provider_id IN ({$idList}) ORDER BY id ASC");
            $docsByProvider = [];
            if ($docRes) {
                while ($doc = $docRes->fetch_assoc()) {
                    $docsByProvider[$doc['provider_id']][] = $doc;
                }
            }
            foreach ($providers as &$p) {
                $p['documents'] = $docsByProvider[$p['id']] ?? [];
            }
        }

        // 3. Society info from test2
        $society = null;
        if ($pacsId !== null && $pacsId > 0) {
            $socStmt = $this->db->prepare(
                "SELECT sno AS id, col4 AS name, col2 AS district_id, col5 AS tehseel_id, col6 AS block_id, 
                        col31 AS sachiv_name, col32 AS contact_no 
                 FROM test2 WHERE sno = ? LIMIT 1"
            );
            if ($socStmt) {
                $socStmt->bind_param("i", $pacsId);
                $socStmt->execute();
                $socRes = $socStmt->get_result();
                $society = $socRes->fetch_assoc();
                $socStmt->close();
            }
        }

        // 4. Today's providers
        $todaysProviders = [];
        $today = date('Y-m-d');
        foreach ($providers as $pr) {
            if (!empty($pr['created_at']) && date('Y-m-d', strtotime($pr['created_at'])) === $today) {
                $todaysProviders[] = $pr;
            }
        }

        return [
            'pacs_id'          => $pacsId,
            'society'          => $society,
            'metrics'          => $metrics,
            'todays_providers' => $todaysProviders,
            'providers'        => $providers
        ];
    }
}
