<?php
/**
 * Notification Data Model
 * Repository Pattern with MySQLi Prepared Statements
 * Manages in-app notifications for Service Providers
 */

declare(strict_types=1);

require_once __DIR__ . '/../../../config/database.php';

class Notification {
    private mysqli $db;

    public function __construct() {
        $this->db = Database::getConnection();
    }

    /**
     * Create a new in-app notification
     */
    public function create(?int $providerId, string $title, string $body, string $type = 'general', $data = null): int {
        $stmt = $this->db->prepare(
            "INSERT INTO notifications (provider_id, title, body, type, data, is_read) VALUES (?, ?, ?, ?, ?, 0)"
        );
        if (!$stmt) return 0;

        $jsonPayload = is_array($data) ? json_encode($data, JSON_UNESCAPED_UNICODE) : (is_string($data) ? $data : null);

        $stmt->bind_param("issss", $providerId, $title, $body, $type, $jsonPayload);
        $stmt->execute();
        $id = (int)$this->db->insert_id;
        $stmt->close();

        return $id;
    }

    /**
     * Get notifications for a provider (includes provider-specific and broadcast)
     */
    public function getByProvider(int $providerId, int $limit = 50, int $offset = 0): array {
        $stmt = $this->db->prepare(
            "SELECT id, provider_id, title, body, type, data, is_read, created_at 
             FROM notifications 
             WHERE provider_id = ? OR provider_id IS NULL 
             ORDER BY id DESC 
             LIMIT ? OFFSET ?"
        );
        if (!$stmt) return [];

        $stmt->bind_param("iii", $providerId, $limit, $offset);
        $stmt->execute();
        $res = $stmt->get_result();
        $rows = $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
        $stmt->close();

        foreach ($rows as &$r) {
            $r['id'] = (int)$r['id'];
            $r['is_read'] = (bool)$r['is_read'];
            if (!empty($r['data'])) {
                $decoded = json_decode($r['data'], true);
                $r['data'] = $decoded !== null ? $decoded : $r['data'];
            }
        }

        return $rows;
    }

    /**
     * Get unread notification count
     */
    public function getUnreadCount(int $providerId): int {
        $stmt = $this->db->prepare(
            "SELECT COUNT(*) AS total FROM notifications WHERE (provider_id = ? OR provider_id IS NULL) AND is_read = 0"
        );
        if (!$stmt) return 0;

        $stmt->bind_param("i", $providerId);
        $stmt->execute();
        $res = $stmt->get_result();
        $row = $res ? $res->fetch_assoc() : null;
        $stmt->close();

        return (int)($row['total'] ?? 0);
    }

    /**
     * Mark a specific notification as read
     */
    public function markAsRead(int $id, int $providerId): bool {
        $stmt = $this->db->prepare(
            "UPDATE notifications SET is_read = 1 WHERE id = ? AND (provider_id = ? OR provider_id IS NULL)"
        );
        if (!$stmt) return false;

        $stmt->bind_param("ii", $id, $providerId);
        $success = $stmt->execute();
        $stmt->close();

        return $success;
    }

    /**
     * Mark all notifications as read for a provider
     */
    public function markAllAsRead(int $providerId): bool {
        $stmt = $this->db->prepare(
            "UPDATE notifications SET is_read = 1 WHERE (provider_id = ? OR provider_id IS NULL) AND is_read = 0"
        );
        if (!$stmt) return false;

        $stmt->bind_param("i", $providerId);
        $success = $stmt->execute();
        $stmt->close();

        return $success;
    }
}
