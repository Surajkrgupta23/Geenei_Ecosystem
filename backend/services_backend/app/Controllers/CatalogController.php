<?php
/**
 * Catalog Controller (Categories & Services Rate Card)
 * Path: backend/services_backend/app/Controllers/CatalogController.php
 */

declare(strict_types=1);

require_once dirname(__DIR__, 3) . '/config/database.php';

class CatalogController {
    private mysqli $db;

    public function __construct() {
        $this->db = Database::getConnection();
    }

    public function listCategories(): void {
        $sql = "SELECT c.*,
                       (SELECT COUNT(*) FROM services s
                        WHERE s.category_id = c.id AND s.is_active = 1 AND s.deleted_at IS NULL) AS service_count
                FROM categories c
                WHERE c.status = 1
                ORDER BY c.id ASC";
        $res = $this->db->query($sql);
        $categories = $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
        Response::success('Categories loaded', ['categories' => $categories]);
    }

    public function listServicesByCategory(): void {
        $categoryId = isset($_GET['category_id']) ? (int) $_GET['category_id'] : null;
        $sql = "SELECT s.*, c.name AS category_name, c.icon AS category_icon
                FROM services s
                INNER JOIN categories c ON c.id = s.category_id
                WHERE s.deleted_at IS NULL AND s.is_active = 1";
        if ($categoryId !== null && $categoryId > 0) {
            $sql .= " AND s.category_id = ? ORDER BY s.display_order ASC, s.id DESC";
            $stmt = $this->db->prepare($sql);
            $stmt->bind_param("i", $categoryId);
            $stmt->execute();
            $services = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
        } else {
            $sql .= " ORDER BY s.display_order ASC, s.id DESC";
            $res = $this->db->query($sql);
            $services = $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
        }
        Response::success('Services loaded', ['services' => $services]);
    }

    public function listBanners(): void {
        $res = $this->db->query("SELECT * FROM app_banners WHERE is_active = 1 ORDER BY display_order ASC, id DESC");
        $banners = $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
        Response::success('Banners loaded', ['banners' => $banners]);
    }
}
