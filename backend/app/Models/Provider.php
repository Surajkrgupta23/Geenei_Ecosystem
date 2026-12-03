<?php
/**
 * Provider Data Model
 * Repository Pattern with MySQLi Prepared Statements
 * Fully Normalized Schema: Master Entity (providers) & Relation Entity (provider_documents)
 * Prevents SQL Injection & Follows SOP Standards
 */

declare(strict_types=1);

require_once __DIR__ . '/../../config/database.php';

class Provider {
    private mysqli $db;

    public function __construct() {
        $this->db = Database::getConnection();
    }

    /**
     * Attach related KYC documents from provider_documents table
     * Automatically synthesizes primary id_type & id_number for API backward compatibility
     */
    private function attachDocuments(array $row): array {
        $providerId = (int)$row['id'];
        $stmt = $this->db->prepare("SELECT id, document_type, document_number, file_path, verification_status, rejection_reason, created_at, updated_at FROM provider_documents WHERE provider_id = ? ORDER BY id ASC");
        if ($stmt) {
            $stmt->bind_param("i", $providerId);
            $stmt->execute();
            $result = $stmt->get_result();
            $docs = $result ? $result->fetch_all(MYSQLI_ASSOC) : [];
            $stmt->close();
            $row['documents'] = $docs;

            if (!empty($docs)) {
                $primary = $docs[0];
                $row['id_type'] = $primary['document_type'] ?? '';
                $row['id_number'] = $primary['document_number'] ?? '';
                $row['id_document'] = $primary['file_path'] ?? '';
            } else {
                $row['id_type'] = $row['id_type'] ?? '';
                $row['id_number'] = $row['id_number'] ?? '';
                $row['id_document'] = $row['id_document'] ?? '';
            }
        } else {
            $row['documents'] = [];
        }
        return $row;
    }

    private function getBaseQuery(): string {
        return "SELECT 
            p.*,
            COALESCE(d.district_name, '') AS district_name,
            COALESCE(t.tehseel_name, '') AS tehseel_name,
            COALESCE(b.block_name, '') AS block_name,
            COALESCE(s.col4, '') AS pacs_name
        FROM providers p
        LEFT JOIN master_district d ON p.district_id = d.sno
        LEFT JOIN master_tehseel t ON p.tehseel_id = t.sno
        LEFT JOIN master_block b ON p.block_id = b.sno
        LEFT JOIN test2 s ON p.pacs_id = s.sno";
    }

    public function findByPhone(string $phone): ?array {
        $base = $this->getBaseQuery();
        $stmt = $this->db->prepare("{$base} WHERE p.phone = ? LIMIT 1");
        $stmt->bind_param("s", $phone);
        $stmt->execute();
        $result = $stmt->get_result();
        $row = $result->fetch_assoc();
        $stmt->close();
        return $row ? $this->attachDocuments($row) : null;
    }

    public function findByEmail(string $email): ?array {
        $base = $this->getBaseQuery();
        $stmt = $this->db->prepare("{$base} WHERE p.email = ? LIMIT 1");
        $stmt->bind_param("s", $email);
        $stmt->execute();
        $result = $stmt->get_result();
        $row = $result->fetch_assoc();
        $stmt->close();
        return $row ? $this->attachDocuments($row) : null;
    }

    public function findById(int $id): ?array {
        $base = $this->getBaseQuery();
        $stmt = $this->db->prepare("{$base} WHERE p.id = ? LIMIT 1");
        $stmt->bind_param("i", $id);
        $stmt->execute();
        $result = $stmt->get_result();
        $row = $result->fetch_assoc();
        $stmt->close();
        return $row ? $this->attachDocuments($row) : null;
    }

    public function findByToken(string $token): ?array {
        $base = $this->getBaseQuery();
        $stmt = $this->db->prepare("{$base} WHERE p.auth_token = ? LIMIT 1");
        $stmt->bind_param("s", $token);
        $stmt->execute();
        $result = $stmt->get_result();
        $row = $result->fetch_assoc();
        $stmt->close();
        return $row ? $this->attachDocuments($row) : null;
    }

    /**
     * Create new master provider record (Normalized: foreign keys only, no duplicate location names)
     */
    public function create(array $data): int {
        $sql = "INSERT INTO providers (
            name, phone, email, password, category, experience_years, 
            city, profile_photo, verification_status, 
            auth_token, fcm_token, token_expires_at,
            district_id, tehseel_id, block_id, pacs_id,
            bank_name, account_holder_name, account_number, ifsc_code, bank_branch
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)";

        $stmt = $this->db->prepare($sql);
        
        $name             = $data['name'];
        $phone            = $data['phone'];
        $email            = $data['email'];
        $password         = $data['password'];
        $category         = $data['category'];
        $expYears         = (int)($data['experience_years'] ?? 0);
        $city             = $data['city'];
        $profilePhoto     = $data['profile_photo'] ?? null;
        $status           = $data['verification_status'] ?? 'pending_verification';
        $authToken        = $data['auth_token'];
        $fcmToken         = $data['fcm_token'] ?? null;
        $expiresAt        = $data['token_expires_at'] ?? null;
        $districtId       = isset($data['district_id']) && $data['district_id'] !== '' ? (int)$data['district_id'] : null;
        $tehseelId        = isset($data['tehseel_id']) && $data['tehseel_id'] !== '' ? (int)$data['tehseel_id'] : null;
        $blockId          = isset($data['block_id']) && $data['block_id'] !== '' ? (int)$data['block_id'] : null;
        $pacsId           = isset($data['pacs_id']) && $data['pacs_id'] !== '' ? (int)$data['pacs_id'] : null;
        $bankName         = $data['bank_name'] ?? null;
        $accHolderName    = $data['account_holder_name'] ?? null;
        $accNumber        = $data['account_number'] ?? null;
        $ifscCode         = $data['ifsc_code'] ?? null;
        $bankBranch       = $data['bank_branch'] ?? null;

        $stmt->bind_param(
            "sssssissssssiiiisssss",
            $name, $phone, $email, $password, $category, $expYears,
            $city, $profilePhoto, $status,
            $authToken, $fcmToken, $expiresAt,
            $districtId, $tehseelId, $blockId, $pacsId,
            $bankName, $accHolderName, $accNumber, $ifscCode, $bankBranch
        );

        $stmt->execute();
        $newId = (int)$this->db->insert_id;
        $stmt->close();

        return $newId;
    }

    public function updateFcmToken(int $id, string $fcmToken): bool {
        $stmt = $this->db->prepare("UPDATE providers SET fcm_token = ? WHERE id = ?");
        $stmt->bind_param("si", $fcmToken, $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }

    public function updateToken(int $id, string $token, ?string $expiresAt = null): bool {
        $stmt = $this->db->prepare("UPDATE providers SET auth_token = ?, token_expires_at = ? WHERE id = ?");
        $stmt->bind_param("ssi", $token, $expiresAt, $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }

    public function updateStatus(int $id, string $status, ?string $reason = null): bool {
        $stmt = $this->db->prepare("UPDATE providers SET verification_status = ?, rejection_reason = ? WHERE id = ?");
        $stmt->bind_param("ssi", $status, $reason, $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }

    public function updateProfilePhoto(int $id, string $photoPath): bool {
        $stmt = $this->db->prepare("UPDATE providers SET profile_photo = ? WHERE id = ?");
        $stmt->bind_param("si", $photoPath, $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }

    public function getAll(?string $status = null): array {
        $base = $this->getBaseQuery();
        $validStatuses = ['pending_verification', 'under_review', 'verified', 'rejected'];
        if ($status && in_array($status, $validStatuses, true)) {
            $stmt = $this->db->prepare("{$base} WHERE p.verification_status = ? ORDER BY p.id DESC");
            $stmt->bind_param("s", $status);
            $stmt->execute();
            $result = $stmt->get_result();
            $rows = $result->fetch_all(MYSQLI_ASSOC);
            $stmt->close();
        } else {
            $result = $this->db->query("{$base} ORDER BY p.id DESC");
            $rows = $result ? $result->fetch_all(MYSQLI_ASSOC) : [];
        }

        if (!empty($rows)) {
            $ids = array_column($rows, 'id');
            $idList = implode(',', array_map('intval', $ids));
            $docRes = $this->db->query("SELECT * FROM provider_documents WHERE provider_id IN ({$idList}) ORDER BY id ASC");
            $docsByProvider = [];
            if ($docRes) {
                while ($doc = $docRes->fetch_assoc()) {
                    $docsByProvider[$doc['provider_id']][] = $doc;
                }
            }
            foreach ($rows as &$r) {
                $r['documents'] = $docsByProvider[$r['id']] ?? [];
                if (!empty($r['documents'])) {
                    $r['id_type'] = $r['documents'][0]['document_type'] ?? '';
                    $r['id_number'] = $r['documents'][0]['document_number'] ?? '';
                }
            }
        }

        return $rows;
    }
}
