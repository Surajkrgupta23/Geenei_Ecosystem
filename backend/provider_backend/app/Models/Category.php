<?php
/**
 * Category Data Model
 * Technology: MySQLi Prepared Statements
 * Follows SOP Standards
 */

declare(strict_types=1);

require_once __DIR__ . '/../../../config/database.php';

class Category {
    private mysqli $db;

    public function __construct() {
        $this->db = Database::getConnection();
    }

    /**
     * Get all categories (optionally filter by status: 1 = active)
     */
    public function getAll(?int $status = null): array {
        if ($status !== null) {
            $stmt = $this->db->prepare("SELECT * FROM categories WHERE status = ? ORDER BY id ASC");
            $stmt->bind_param("i", $status);
            $stmt->execute();
            $result = $stmt->get_result();
            $rows = $result->fetch_all(MYSQLI_ASSOC);
            $stmt->close();
            return $rows;
        }

        $result = $this->db->query("SELECT * FROM categories ORDER BY id DESC");
        return $result ? $result->fetch_all(MYSQLI_ASSOC) : [];
    }

    /**
     * Create new category
     */
    public function create(string $name, string $icon = '🛠️', ?string $description = null, ?string $imageUrl = null): int {
        $stmt = $this->db->prepare("INSERT INTO categories (name, icon, image_url, description, status) VALUES (?, ?, ?, ?, 1)");
        $stmt->bind_param("ssss", $name, $icon, $imageUrl, $description);
        $stmt->execute();
        $newId = (int)$this->db->insert_id;
        $stmt->close();
        return $newId;
    }

    /**
     * Update full category details
     */
    public function update(int $id, string $name, string $icon = '🛠️', ?string $description = null, ?string $imageUrl = null, int $status = 1): bool {
        if ($imageUrl !== null && $imageUrl !== '') {
            $stmt = $this->db->prepare("UPDATE categories SET name = ?, icon = ?, image_url = ?, description = ?, status = ? WHERE id = ?");
            $stmt->bind_param("ssssii", $name, $icon, $imageUrl, $description, $status, $id);
        } else {
            $stmt = $this->db->prepare("UPDATE categories SET name = ?, icon = ?, description = ?, status = ? WHERE id = ?");
            $stmt->bind_param("sssii", $name, $icon, $description, $status, $id);
        }
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }

    /**
     * Update category image
     */
    public function updateImage(int $id, string $imageUrl): bool {
        $stmt = $this->db->prepare("UPDATE categories SET image_url = ? WHERE id = ?");
        $stmt->bind_param("si", $imageUrl, $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }

    /**
     * Update category icon
     */
    public function updateIcon(int $id, string $icon): bool {
        $stmt = $this->db->prepare("UPDATE categories SET icon = ? WHERE id = ?");
        $stmt->bind_param("si", $icon, $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }

    /**
     * Toggle category active/inactive status
     */
    public function toggleStatus(int $id): bool {
        $stmt = $this->db->prepare("UPDATE categories SET status = IF(status = 1, 0, 1) WHERE id = ?");
        $stmt->bind_param("i", $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }

    /**
     * Delete category by ID (removes soft-deleted services under it if no bookings reference them)
     */
    public function delete(int $id): bool {
        $clean = $this->db->prepare("DELETE FROM services WHERE category_id = ? AND deleted_at IS NOT NULL");
        $clean->bind_param("i", $id);
        $clean->execute();
        $clean->close();

        $stmt = $this->db->prepare("DELETE FROM categories WHERE id = ?");
        $stmt->bind_param("i", $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }
}
