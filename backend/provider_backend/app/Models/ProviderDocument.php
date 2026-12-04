<?php
/**
 * ProviderDocument Model
 * Repository Pattern with MySQLi Prepared Statements
 * Stores and manages individual partner KYC documents per verification request
 */

declare(strict_types=1);

require_once __DIR__ . '/../../../config/database.php';

class ProviderDocument {
    private mysqli $db;

    public function __construct() {
        $this->db = Database::getConnection();
    }

    /**
     * Add a document for a provider (optionally linked to a verification request_id)
     */
    public function addDocument(
        int $providerId,
        string $docType,
        string $docNumber,
        ?string $filePath,
        ?int $requestId = null
    ): int {
        $stmt = $this->db->prepare("
            INSERT INTO provider_documents (provider_id, request_id, document_type, document_number, file_path, verification_status)
            VALUES (?, ?, ?, ?, ?, 'pending')
        ");
        $stmt->bind_param("iisss", $providerId, $requestId, $docType, $docNumber, $filePath);
        $stmt->execute();
        $insertId = (int)$this->db->insert_id;
        $stmt->close();
        return $insertId;
    }

    /**
     * Find single document by ID with resolved reviewer name (3NF JOIN)
     */
    public function findById(int $id): ?array {
        $stmt = $this->db->prepare("
            SELECT d.*,
                   COALESCE(
                       CASE d.verified_by_role
                           WHEN 'admin' THEN COALESCE(NULLIF(TRIM(a.name), ''), CONCAT('@', a.username))
                           WHEN 'pacs' THEN COALESCE(NULLIF(TRIM(s.col31), ''), s.col4)
                           ELSE NULL
                       END,
                       ''
                   ) AS verified_by_name
            FROM provider_documents d
            LEFT JOIN admins a ON d.verified_by_role = 'admin' AND d.verified_by_id = a.id
            LEFT JOIN test2 s ON d.verified_by_role = 'pacs' AND d.verified_by_id = s.sno
            WHERE d.id = ?
            LIMIT 1
        ");
        $stmt->bind_param("i", $id);
        $stmt->execute();
        $res = $stmt->get_result();
        $row = $res ? $res->fetch_assoc() : null;
        $stmt->close();
        return $row ?: null;
    }

    /**
     * Get all documents for a provider with resolved reviewer names (3NF JOIN)
     */
    public function getByProviderId(int $providerId): array {
        $stmt = $this->db->prepare("
            SELECT d.*,
                   COALESCE(
                       CASE d.verified_by_role
                           WHEN 'admin' THEN COALESCE(NULLIF(TRIM(a.name), ''), CONCAT('@', a.username))
                           WHEN 'pacs' THEN COALESCE(NULLIF(TRIM(s.col31), ''), s.col4)
                           ELSE NULL
                       END,
                       ''
                   ) AS verified_by_name
            FROM provider_documents d
            LEFT JOIN admins a ON d.verified_by_role = 'admin' AND d.verified_by_id = a.id
            LEFT JOIN test2 s ON d.verified_by_role = 'pacs' AND d.verified_by_id = s.sno
            WHERE d.provider_id = ?
            ORDER BY d.id ASC
        ");
        $stmt->bind_param("i", $providerId);
        $stmt->execute();
        $result = $stmt->get_result();
        $rows = $result ? $result->fetch_all(MYSQLI_ASSOC) : [];
        $stmt->close();
        return $rows;
    }

    /**
     * Update verification status of a document with 3NF reviewer role + ID (no name stored)
     */
    public function updateStatus(
        int $id,
        string $status,
        ?string $reason = null,
        ?string $verifiedByRole = null,
        ?int $verifiedById = null
    ): bool {
        $stmt = $this->db->prepare("
            UPDATE provider_documents
            SET verification_status = ?,
                rejection_reason = ?,
                verified_by_role = ?,
                verified_by_id = ?,
                verified_at = NOW()
            WHERE id = ?
        ");
        $stmt->bind_param("sssii", $status, $reason, $verifiedByRole, $verifiedById, $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }
}
