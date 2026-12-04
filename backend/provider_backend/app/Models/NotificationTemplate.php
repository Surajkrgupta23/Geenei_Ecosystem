<?php
/**
 * Notification Template Data Model
 * Dynamic Template Engine for In-App & Push Notifications
 * Stored in MySQL database so templates can be updated without code changes
 */

declare(strict_types=1);

require_once __DIR__ . '/../../../config/database.php';

class NotificationTemplate {
    private mysqli $db;

    public function __construct() {
        $this->db = Database::getConnection();
    }

    /**
     * Get all active & inactive templates for Admin management
     */
    public function getAll(): array {
        $res = $this->db->query("SELECT * FROM notification_templates ORDER BY id ASC");
        $rows = $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
        foreach ($rows as &$r) {
            $r['id'] = (int)$r['id'];
            $r['is_active'] = (bool)$r['is_active'];
        }
        return $rows;
    }

    /**
     * Get single template by its unique key
     */
    public function getByKey(string $key): ?array {
        $stmt = $this->db->prepare("SELECT * FROM notification_templates WHERE template_key = ? LIMIT 1");
        if (!$stmt) return null;

        $stmt->bind_param("s", $key);
        $stmt->execute();
        $res = $stmt->get_result();
        $row = $res ? $res->fetch_assoc() : null;
        $stmt->close();

        if ($row) {
            $row['id'] = (int)$row['id'];
            $row['is_active'] = (bool)$row['is_active'];
        }

        return $row;
    }

    /**
     * Render a template by key, substituting placeholders like {name}, {category}, {city}, {reason}
     * Returns: ['title' => string, 'body' => string, 'is_active' => bool]
     */
    public function render(string $key, array $variables = [], ?string $fallbackTitle = null, ?string $fallbackBody = null): array {
        $tpl = $this->getByKey($key);

        if (!$tpl) {
            $title = $fallbackTitle ?? 'सूचना (Notification)';
            $body  = $fallbackBody ?? '';
            $isActive = true;
        } else {
            $title    = $tpl['title'];
            $body     = $tpl['body'];
            $isActive = (bool)$tpl['is_active'];
        }

        // Replace all {variable} placeholders with actual values
        foreach ($variables as $vKey => $vVal) {
            $strVal = is_scalar($vVal) ? (string)$vVal : '';
            $search = '{' . $vKey . '}';
            $title  = str_replace($search, $strVal, $title);
            $body   = str_replace($search, $strVal, $body);
        }

        return [
            'title'     => $title,
            'body'      => $body,
            'is_active' => $isActive,
        ];
    }

    /**
     * Update template by key
     */
    public function update(string $key, string $title, string $body, bool $isActive = true): bool {
        $stmt = $this->db->prepare(
            "UPDATE notification_templates SET title = ?, body = ?, is_active = ? WHERE template_key = ?"
        );
        if (!$stmt) return false;

        $activeInt = $isActive ? 1 : 0;
        $stmt->bind_param("ssis", $title, $body, $activeInt, $key);
        $success = $stmt->execute();
        $stmt->close();

        return $success;
    }

    /**
     * Update template by ID
     */
    public function updateById(int $id, string $title, string $body, bool $isActive = true): bool {
        $stmt = $this->db->prepare(
            "UPDATE notification_templates SET title = ?, body = ?, is_active = ? WHERE id = ?"
        );
        if (!$stmt) return false;

        $activeInt = $isActive ? 1 : 0;
        $stmt->bind_param("ssii", $title, $body, $activeInt, $id);
        $success = $stmt->execute();
        $stmt->close();

        return $success;
    }
}
