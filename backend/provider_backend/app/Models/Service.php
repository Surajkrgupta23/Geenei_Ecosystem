<?php
/**
 * Service Model
 * Path: backend/app/Models/Service.php
 * Technology: MySQLi Prepared Statements
 */

declare(strict_types=1);

require_once __DIR__ . '/../../../config/database.php';

class Service {
    private mysqli $db;

    public function __construct() {
        $this->db = Database::getConnection();
    }

    public function getAll(?int $categoryId = null): array {
        $sql = "SELECT s.*, c.name AS category_name, c.icon AS category_icon
                FROM services s
                INNER JOIN categories c ON c.id = s.category_id
                WHERE s.deleted_at IS NULL";

        if ($categoryId !== null && $categoryId > 0) {
            $sql .= " AND s.category_id = ? ORDER BY s.display_order ASC, s.id DESC";
            $stmt = $this->db->prepare($sql);
            $stmt->bind_param("i", $categoryId);
            $stmt->execute();
            return $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
        }

        $sql .= " ORDER BY c.name ASC, s.display_order ASC, s.id DESC";
        $res = $this->db->query($sql);
        return $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
    }

    public function findById(int $id): ?array {
        $stmt = $this->db->prepare("SELECT * FROM services WHERE id = ? AND deleted_at IS NULL");
        $stmt->bind_param("i", $id);
        $stmt->execute();
        $row = $stmt->get_result()->fetch_assoc();
        return $row ?: null;
    }

    public function create(array $data, ?int $actorId = null, ?string $reason = null): int {
        $this->setAuditContext($actorId, $reason ?? 'Initial service price');

        $slug = $this->generateUniqueSlug($data['name']);
        $categoryId = (int) $data['category_id'];
        $name = (string) $data['name'];
        $desc = $data['description'] ?? null;
        $imageUrl = $data['image_url'] ?? null;
        $basePrice = number_format((float) $data['base_price'], 2, '.', '');
        $pricingType = (string) ($data['pricing_type'] ?? 'fixed');
        $taxPct = number_format((float) ($data['tax_percentage'] ?? 0), 2, '.', '');
        $duration = !empty($data['duration_minutes']) ? (int) $data['duration_minutes'] : null;
        $displayOrder = (int) ($data['display_order'] ?? 0);
        $metadataJson = $data['metadata_json'] ?? null;
        $isActive = isset($data['is_active']) ? (int) $data['is_active'] : 1;

        $stmt = $this->db->prepare(
            "INSERT INTO services
                (category_id, name, slug, description, image_url, base_price, pricing_type, tax_percentage, duration_minutes, display_order, metadata_json, is_active)
             VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
        );
        $stmt->bind_param(
            "isssssssiisi",
            $categoryId,
            $name,
            $slug,
            $desc,
            $imageUrl,
            $basePrice,
            $pricingType,
            $taxPct,
            $duration,
            $displayOrder,
            $metadataJson,
            $isActive
        );
        $stmt->execute();
        return (int) $this->db->insert_id;
    }

    public function update(int $id, array $data, ?int $actorId = null, ?string $reason = null): bool {
        $this->setAuditContext($actorId, $reason);

        $categoryId = (int) $data['category_id'];
        $name = (string) $data['name'];
        $desc = $data['description'] ?? null;
        $basePrice = number_format((float) $data['base_price'], 2, '.', '');
        $pricingType = (string) ($data['pricing_type'] ?? 'fixed');
        $taxPct = number_format((float) ($data['tax_percentage'] ?? 0), 2, '.', '');
        $duration = !empty($data['duration_minutes']) ? (int) $data['duration_minutes'] : null;
        $displayOrder = (int) ($data['display_order'] ?? 0);
        $metadataJson = $data['metadata_json'] ?? null;
        $isActive = isset($data['is_active']) ? (int) $data['is_active'] : 1;

        if (!empty($data['image_url'])) {
            $imageUrl = (string) $data['image_url'];
            $stmt = $this->db->prepare(
                "UPDATE services SET category_id = ?, name = ?, description = ?, image_url = ?,
                 base_price = ?, pricing_type = ?, tax_percentage = ?, duration_minutes = ?,
                 display_order = ?, metadata_json = ?, is_active = ? WHERE id = ? AND deleted_at IS NULL"
            );
            $stmt->bind_param(
                "issssssiisii",
                $categoryId,
                $name,
                $desc,
                $imageUrl,
                $basePrice,
                $pricingType,
                $taxPct,
                $duration,
                $displayOrder,
                $metadataJson,
                $isActive,
                $id
            );
        } else {
            $stmt = $this->db->prepare(
                "UPDATE services SET category_id = ?, name = ?, description = ?,
                 base_price = ?, pricing_type = ?, tax_percentage = ?, duration_minutes = ?,
                 display_order = ?, metadata_json = ?, is_active = ? WHERE id = ? AND deleted_at IS NULL"
            );
            $stmt->bind_param(
                "isssssiisii",
                $categoryId,
                $name,
                $desc,
                $basePrice,
                $pricingType,
                $taxPct,
                $duration,
                $displayOrder,
                $metadataJson,
                $isActive,
                $id
            );
        }

        return $stmt->execute();
    }

    public function toggleStatus(int $id): bool {
        $stmt = $this->db->prepare("UPDATE services SET is_active = IF(is_active = 1, 0, 1) WHERE id = ? AND deleted_at IS NULL");
        $stmt->bind_param("i", $id);
        return $stmt->execute();
    }

    public function softDelete(int $id): bool {
        $stmt = $this->db->prepare("UPDATE services SET deleted_at = NOW(), is_active = 0 WHERE id = ? AND deleted_at IS NULL");
        $stmt->bind_param("i", $id);
        return $stmt->execute();
    }

    public function getPriceLogs(int $serviceId): array {
        $stmt = $this->db->prepare(
            "SELECT id, service_id, old_price, new_price, change_type, reason, actor_role, actor_id, created_at
             FROM service_price_logs
             WHERE service_id = ?
             ORDER BY id DESC"
        );
        $stmt->bind_param("i", $serviceId);
        $stmt->execute();
        return $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    }

    private function setAuditContext(?int $actorId, ?string $reason): void {
        $stmt = $this->db->prepare("SET @audit_actor_role = 'admin', @audit_actor_id = ?, @audit_reason = ?");
        $stmt->bind_param("is", $actorId, $reason);
        $stmt->execute();
    }

    private function generateUniqueSlug(string $name): string {
        $base = strtolower(trim((string) preg_replace('/[^A-Za-z0-9-]+/', '-', $name), '-'));
        if ($base === '') {
            $base = 'service';
        }
        $slug = $base;
        $i = 1;
        while (true) {
            $stmt = $this->db->prepare("SELECT id FROM services WHERE slug = ? LIMIT 1");
            $stmt->bind_param("s", $slug);
            $stmt->execute();
            if (!$stmt->get_result()->fetch_assoc()) {
                return $slug;
            }
            $slug = $base . '-' . $i;
            $i++;
        }
    }
}
