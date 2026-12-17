<?php
/**
 * Admin Controller
 * Path: backend/app/Controllers/AdminController.php
 * Handles Admin Operations: Partner Verification & Category Management
 */

declare(strict_types=1);

require_once __DIR__ . '/../Models/Provider.php';
require_once __DIR__ . '/../Models/ProviderDocument.php';
require_once __DIR__ . '/../Models/Category.php';
require_once __DIR__ . '/../Models/Service.php';
require_once __DIR__ . '/../Helpers/Response.php';

class AdminController {
    private Provider $providerModel;
    private ProviderDocument $documentModel;
    private Category $categoryModel;
    private Service $serviceModel;

    public function __construct() {
        $this->providerModel = new Provider();
        $this->documentModel = new ProviderDocument();
        $this->categoryModel = new Category();
        $this->serviceModel = new Service();
    }

    /**
     * Resolve currently logged-in Admin ID from PHP session (3NF actor tracking).
     */
    private function resolveAdminActorId(array $input): int {
        if (session_status() === PHP_SESSION_NONE && !headers_sent()) {
            @session_start();
        }
        $sessionId = (int)($_SESSION['admin_user']['id'] ?? 0);
        if ($sessionId > 0) {
            return $sessionId;
        }
        $inputId = (int)($input['admin_id'] ?? 0);
        return $inputId > 0 ? $inputId : 1;
    }

    /**
     * List all providers for Admin
     * GET /api?action=admin-list-providers
     */
    public function listProviders(): void {
        $status = $_GET['status'] ?? null;
        $providers = $this->providerModel->getAll($status);
        Response::success('Providers retrieved successfully', [
            'total'     => count($providers),
            'providers' => $providers
        ]);
    }

    /**
     * Update Provider Verification Status (Admin Level 2 Final Verification)
     * POST /api?action=admin-update-status
     */
    public function updateProviderStatus(array $input): void {
        $providerId = (int)($input['provider_id'] ?? 0);
        $status     = trim((string)($input['status'] ?? ''));
        $reason     = isset($input['reason']) && trim((string)$input['reason']) !== '' ? trim((string)$input['reason']) : null;
        $metadata   = is_array($input['metadata'] ?? null) ? $input['metadata'] : null;

        $validStatuses = ['pending_verification', 'under_review', 'verified', 'rejected'];
        if (!in_array($status, $validStatuses, true)) {
            Response::error('Invalid status. Allowed: ' . implode(', ', $validStatuses));
            return;
        }

        $provider = $this->providerModel->findById($providerId);
        if (!$provider) {
            Response::error('Provider not found', null, 404);
            return;
        }

        $adminId = $this->resolveAdminActorId($input);

        try {
            $this->providerModel->updateStatus($providerId, $status, $reason, 'admin', $adminId, $metadata);
        } catch (\RuntimeException $e) {
            Response::error($e->getMessage(), null, 400);
            return;
        }

        $updatedProvider = $this->providerModel->findById($providerId) ?: $provider;

        require_once __DIR__ . '/../Helpers/FcmService.php';
        $notifResult = FcmService::notifyProviderStatusChange($updatedProvider, $status, $reason);

        Response::success("Provider status updated to {$status}", [
            'provider_id'        => $providerId,
            'status'             => $status,
            'request_id'         => (int)($updatedProvider['active_request_id'] ?? 0),
            'attempt_count'      => (int)($updatedProvider['attempt_count'] ?? 1),
            'max_attempts'       => (int)($updatedProvider['max_attempts'] ?? 3),
            'remaining_attempts' => (int)($updatedProvider['remaining_attempts'] ?? 0),
            'can_reapply'        => (bool)($updatedProvider['can_reapply'] ?? false),
            'push_sent'          => $notifResult['push_sent'],
            'push_error'         => $notifResult['push_error'],
            'in_app_saved'       => $notifResult['in_app_saved'],
        ]);
    }

    /**
     * Verify or Reject an Individual KYC Document (with 3NF Admin Reviewer & Immutable Log)
     * POST /api?action=admin-verify-document
     */
    public function verifyDocument(array $input): void {
        $docId  = (int)($input['document_id'] ?? 0);
        $status = trim((string)($input['status'] ?? ''));
        $reason = isset($input['reason']) && trim((string)$input['reason']) !== '' ? trim((string)$input['reason']) : null;

        if ($docId <= 0 || !in_array($status, ['verified', 'rejected'], true)) {
            Response::error('Valid document_id and status (verified|rejected) are required', null, 400);
            return;
        }

        $doc = $this->documentModel->findById($docId);
        if (!$doc) {
            Response::error('Document not found', null, 404);
            return;
        }

        $adminId = $this->resolveAdminActorId($input);
        $this->documentModel->updateStatus($docId, $status, $reason, 'admin', $adminId);
        $this->providerModel->logDocumentReview(
            (int)$doc['provider_id'],
            $docId,
            (string)($doc['document_type'] ?? 'Document'),
            $status,
            'admin',
            $adminId,
            $reason
        );

        $updatedDoc = $this->documentModel->findById($docId);
        Response::success("Document marked as {$status}", [
            'document' => $updatedDoc,
        ]);
    }

    /**
     * Diagnostic endpoint to test Firebase Push Notification delivery
     * Supports single user (`provider_id`), selected users (`provider_ids`),
     * or broadcast/segment topic (`topic`, e.g. `all_users`, `all_partners`, `status_verified`).
     * GET/POST /api?action=admin-test-push
     */
    public function testPush(array $input): void {
        require_once __DIR__ . '/../Helpers/FcmService.php';
        $title = trim((string)($input['title'] ?? '🔔 Geenei Notification'));
        $body  = trim((string)($input['body'] ?? 'Geenei - सेवा साथी की ओर से महत्वपूर्ण सूचना!'));
        $topic = trim((string)($input['topic'] ?? ''));

        // Broadcast / Segment Topic Push (All Users or Selected Segment)
        if ($topic !== '') {
            $sent = FcmService::sendToTopic($topic, $title, $body, [
                'type'  => 'topic_broadcast',
                'topic' => $topic,
            ]);
            if ($sent) {
                Response::success("Firebase Topic Push sent to '{$topic}' successfully!", [
                    'topic'        => $topic,
                    'message_name' => FcmService::getLastMessageName(),
                ]);
                return;
            }
            Response::error('Firebase Topic Push failed: ' . (FcmService::getLastError() ?? 'Unknown error'), [
                'topic' => $topic,
                'error' => FcmService::getLastError(),
            ], 500);
            return;
        }

        // Selected Multiple Users Push (`provider_ids` = "1,2,3" or [1,2,3])
        if (!empty($input['provider_ids'])) {
            $rawIds = is_array($input['provider_ids'])
                ? $input['provider_ids']
                : explode(',', (string)$input['provider_ids']);
            $ids = array_values(array_unique(array_filter(array_map('intval', $rawIds), fn($id) => $id > 0)));
            if (empty($ids)) {
                Response::error('Valid provider_ids required', null, 400);
                return;
            }
            $sentCount = 0;
            $failed = [];
            foreach ($ids as $pid) {
                $prov = $this->providerModel->findById($pid);
                $tok = trim((string)($prov['fcm_token'] ?? ''));
                if ($prov && $tok !== '') {
                    $ok = FcmService::sendToDevice($tok, $title, $body, [
                        'type'        => 'selected_push',
                        'provider_id' => (string)$pid,
                    ]);
                    if ($ok) {
                        $sentCount++;
                    } else {
                        $failed[] = ['provider_id' => $pid, 'error' => FcmService::getLastError()];
                    }
                } else {
                    $failed[] = ['provider_id' => $pid, 'error' => 'Missing provider or fcm_token'];
                }
            }
            Response::success("Sent push to {$sentCount}/" . count($ids) . ' selected providers.', [
                'sent_count' => $sentCount,
                'total'      => count($ids),
                'failed'     => $failed,
            ]);
            return;
        }

        // Single Selected User Push (`provider_id`)
        $providerId = (int)($input['provider_id'] ?? 0);
        if ($providerId <= 0) {
            Response::error('provider_id, provider_ids, or topic is required', null, 400);
            return;
        }

        $provider = $this->providerModel->findById($providerId);
        if (!$provider) {
            Response::error('Provider not found', null, 404);
            return;
        }

        $fcmToken = trim((string)($provider['fcm_token'] ?? ''));
        if ($fcmToken === '') {
            Response::error('Provider has no fcm_token saved in database. Please open app and login/sync token first.', [
                'provider_id' => $providerId,
                'has_token'   => false,
            ], 400);
            return;
        }

        $personalBody = trim((string)($input['body'] ?? "नमस्ते {$provider['name']}, आपका Firebase पुश नोटिफिकेशन बिल्कुल सही काम कर रहा है!"));
        $sent = FcmService::sendToDevice($fcmToken, $title, $personalBody, [
            'type'        => 'test_push',
            'provider_id' => (string)$providerId,
        ]);

        if ($sent) {
            Response::success('Firebase Push Notification sent successfully!', [
                'provider_id'  => $providerId,
                'message_name' => FcmService::getLastMessageName(),
            ]);
            return;
        }

        Response::error('Firebase Push failed: ' . (FcmService::getLastError() ?? 'Unknown error'), [
            'provider_id' => $providerId,
            'error'       => FcmService::getLastError(),
        ], 500);
    }

    /**
     * List all categories for Admin
     * GET /api?action=admin-list-categories
     */
    public function listCategories(): void {
        $categories = $this->categoryModel->getAll();
        Response::success('Categories loaded successfully', [
            'total'      => count($categories),
            'categories' => $categories
        ]);
    }

    private function handleCategoryImageUpload(): ?string {
        if (empty($_FILES['image']['name']) || $_FILES['image']['error'] !== UPLOAD_ERR_OK) {
            return null;
        }
        $ext = strtolower(pathinfo($_FILES['image']['name'], PATHINFO_EXTENSION));
        if (!in_array($ext, ['jpg', 'jpeg', 'png', 'webp'], true)) {
            throw new InvalidArgumentException('Only JPG, PNG, and WEBP images are allowed.');
        }
        $uploadDir = __DIR__ . '/../../../assets/categories';
        if (!is_dir($uploadDir)) {
            mkdir($uploadDir, 0775, true);
        }
        $filename = 'cat_' . time() . '_' . bin2hex(random_bytes(4)) . '.' . $ext;
        if (!move_uploaded_file($_FILES['image']['tmp_name'], $uploadDir . '/' . $filename)) {
            throw new RuntimeException('Failed to upload category image.');
        }
        return 'assets/categories/' . $filename;
    }

    /**
     * Add new category by Admin
     * POST /api?action=admin-add-category
     */
    public function addCategory(array $input): void {
        $name = trim($input['name'] ?? '');
        $icon = trim($input['icon'] ?? '🛠️');
        $description = trim($input['description'] ?? '');

        if (empty($name)) {
            Response::validationError(['name' => ['Category name is required.']]);
            return;
        }

        try {
            $imageUrl = $this->handleCategoryImageUpload();
            $newId = $this->categoryModel->create($name, $icon, $description, $imageUrl);
            Response::success('Category created successfully', [
                'id'          => $newId,
                'name'        => $name,
                'icon'        => $icon,
                'image_url'   => $imageUrl,
                'description' => $description
            ], 201);
        } catch (Throwable $e) {
            Response::error('Failed to create category: ' . $e->getMessage(), null, 400);
        }
    }

    /**
     * Update full category details by Admin
     * POST /api?action=admin-update-category
     */
    public function updateCategory(array $input): void {
        $id = (int)($input['id'] ?? 0);
        $name = trim($input['name'] ?? '');
        $icon = trim($input['icon'] ?? '🛠️') ?: '🛠️';
        $description = trim($input['description'] ?? '');
        $status = isset($input['status']) ? (int)$input['status'] : 1;

        if ($id <= 0 || $name === '') {
            Response::error('Valid Category ID and name are required.', null, 422);
            return;
        }

        try {
            $imageUrl = $this->handleCategoryImageUpload();
            $this->categoryModel->update($id, $name, $icon, $description, $imageUrl, $status);
            Response::success('Category updated successfully', [
                'id'          => $id,
                'name'        => $name,
                'icon'        => $icon,
                'image_url'   => $imageUrl,
                'description' => $description,
                'status'      => $status,
            ]);
        } catch (Throwable $e) {
            Response::error('Failed to update category: ' . $e->getMessage(), null, 400);
        }
    }

    /**
     * Update category image by Admin
     * POST /api?action=admin-update-category-image
     */
    public function updateCategoryImage(array $input): void {
        $id = (int)($input['id'] ?? 0);
        if ($id <= 0) {
            Response::error('Invalid Category ID', null, 400);
            return;
        }
        try {
            $imageUrl = $this->handleCategoryImageUpload();
            if (!$imageUrl) {
                Response::error('Please choose an image file.', null, 422);
                return;
            }
            $this->categoryModel->updateImage($id, $imageUrl);
            Response::success('Category image updated', ['id' => $id, 'image_url' => $imageUrl]);
        } catch (Throwable $e) {
            Response::error('Failed to update image: ' . $e->getMessage(), null, 400);
        }
    }

    /**
     * Update category icon by Admin
     * POST /api?action=admin-update-category-icon
     */
    public function updateCategoryIcon(array $input): void {
        $id = (int)($input['id'] ?? 0);
        $icon = trim($input['icon'] ?? '');
        if ($id <= 0 || $icon === '') {
            Response::error('Category ID and icon are required.', null, 422);
            return;
        }
        $this->categoryModel->updateIcon($id, $icon);
        Response::success('Category icon updated', ['id' => $id, 'icon' => $icon]);
    }

    /**
     * Toggle category status by Admin
     * POST /api?action=admin-toggle-category
     */
    public function toggleCategoryStatus(array $input): void {
        $id = (int)($input['id'] ?? 0);
        if ($id <= 0) {
            Response::error('Invalid Category ID', null, 400);
            return;
        }
        $this->categoryModel->toggleStatus($id);
        Response::success('Category status updated', ['id' => $id]);
    }

    /**
     * Delete category by Admin
     * POST /api?action=admin-delete-category
     */
    public function deleteCategory(array $input): void {
        $id = (int)($input['id'] ?? 0);
        if ($id <= 0) {
            Response::error('Invalid Category ID', null, 400);
            return;
        }

        try {
            $this->categoryModel->delete($id);
            Response::success('Category deleted successfully', ['id' => $id]);
        } catch (Throwable $e) {
            Response::error('Is category ke andar services ya bookings maujood hain, isliye delete nahi ho sakti. Aap ise Inactive kar sakte hain.', null, 409);
        }
    }

    /**
     * List all notification templates
     * GET /api?action=admin-list-notification-templates
     */
    public function listNotificationTemplates(): void {
        require_once __DIR__ . '/../Models/NotificationTemplate.php';
        $tplModel = new NotificationTemplate();
        $templates = $tplModel->getAll();

        Response::success('नोटिफिकेशन टेम्प्लेट लोड हो गए', [
            'total'     => count($templates),
            'templates' => $templates,
        ]);
    }

    /**
     * Update a notification template
     * POST /api?action=admin-update-notification-template
     */
    public function updateNotificationTemplate(array $input): void {
        $id       = (int)($input['id'] ?? 0);
        $key      = trim($input['template_key'] ?? '');
        $title    = trim($input['title'] ?? '');
        $body     = trim($input['body'] ?? '');
        $isActive = isset($input['is_active']) ? (bool)$input['is_active'] : true;

        if (empty($title) || empty($body)) {
            Response::validationError([
                'title' => empty($title) ? ['शीर्षक (Title) आवश्यक है'] : [],
                'body'  => empty($body) ? ['संदेश (Body) आवश्यक है'] : [],
            ]);
            return;
        }

        require_once __DIR__ . '/../Models/NotificationTemplate.php';
        $tplModel = new NotificationTemplate();

        $success = false;
        if ($id > 0) {
            $success = $tplModel->updateById($id, $title, $body, $isActive);
        } elseif (!empty($key)) {
            $success = $tplModel->update($key, $title, $body, $isActive);
        } else {
            Response::error('टेम्पलेट ID या Key आवश्यक है', null, 400);
            return;
        }

        if ($success) {
            Response::success('नोटिफिकेशन टेम्प्लेट सफलतापूर्वक अपडेट हो गया।', [
                'id'        => $id,
                'key'       => $key,
                'title'     => $title,
                'body'      => $body,
                'is_active' => $isActive,
            ]);
        } else {
            Response::error('टेम्पलेट अपडेट करने में विफल', null, 500);
        }
    }

    // ==================== SERVICES & PRICE LOGS ====================

    public function listServices(): void {
        $categoryId = isset($_GET['category_id']) ? (int) $_GET['category_id'] : null;
        $services = $this->serviceModel->getAll($categoryId);
        Response::success('Services loaded successfully', [
            'total'    => count($services),
            'services' => $services,
        ]);
    }

    public function saveService(array $input): void {
        $id = isset($input['id']) && $input['id'] !== '' ? (int) $input['id'] : null;
        $categoryId = (int) ($input['category_id'] ?? 0);
        $name = trim($input['name'] ?? '');
        $basePrice = $input['base_price'] ?? '';
        $reason = trim($input['reason'] ?? '');

        if ($categoryId <= 0 || $name === '' || $basePrice === '' || !is_numeric($basePrice) || (float) $basePrice < 0) {
            Response::error('Category, valid service name, and non-negative base price are required.', null, 422);
            return;
        }

        $imageUrl = null;
        if (!empty($_FILES['image']['name']) && $_FILES['image']['error'] === UPLOAD_ERR_OK) {
            $ext = strtolower(pathinfo($_FILES['image']['name'], PATHINFO_EXTENSION));
            $allowed = ['jpg', 'jpeg', 'png', 'webp'];
            if (!in_array($ext, $allowed, true)) {
                Response::error('Only JPG, PNG, and WEBP images are allowed.', null, 422);
                return;
            }
            $uploadDir = __DIR__ . '/../../../uploads/services';
            if (!is_dir($uploadDir)) {
                mkdir($uploadDir, 0775, true);
            }
            $filename = 'srv_' . time() . '_' . bin2hex(random_bytes(4)) . '.' . $ext;
            $targetPath = $uploadDir . '/' . $filename;
            if (!move_uploaded_file($_FILES['image']['tmp_name'], $targetPath)) {
                Response::error('Failed to upload service image.', null, 500);
                return;
            }
            $imageUrl = 'uploads/services/' . $filename;
        }

        // Handle dynamic extra gallery images
        $galleryImages = [];
        if (!empty($input['existing_extra_images'])) {
            $decoded = json_decode((string) $input['existing_extra_images'], true);
            if (is_array($decoded)) {
                foreach ($decoded as $path) {
                    if (is_string($path) && trim($path) !== '') {
                        $galleryImages[] = trim($path);
                    }
                }
            }
        }
        if (!empty($_FILES['extra_images']['name']) && is_array($_FILES['extra_images']['name'])) {
            $uploadDir = __DIR__ . '/../../../uploads/services';
            if (!is_dir($uploadDir)) {
                mkdir($uploadDir, 0775, true);
            }
            $allowed = ['jpg', 'jpeg', 'png', 'webp'];
            foreach ($_FILES['extra_images']['name'] as $idx => $origName) {
                if (empty($origName) || ($_FILES['extra_images']['error'][$idx] ?? UPLOAD_ERR_NO_FILE) !== UPLOAD_ERR_OK) {
                    continue;
                }
                $ext = strtolower(pathinfo($origName, PATHINFO_EXTENSION));
                if (!in_array($ext, $allowed, true)) {
                    continue;
                }
                $filename = 'srv_extra_' . time() . '_' . bin2hex(random_bytes(4)) . '.' . $ext;
                if (move_uploaded_file($_FILES['extra_images']['tmp_name'][$idx], $uploadDir . '/' . $filename)) {
                    $galleryImages[] = 'uploads/services/' . $filename;
                }
            }
        }

        $metadataJson = json_encode(['gallery_images' => array_values(array_unique($galleryImages))]);

        $actorId = $this->resolveAdminActorId($input);
        $payload = [
            'category_id'      => $categoryId,
            'name'             => $name,
            'description'      => trim($input['description'] ?? ''),
            'image_url'        => $imageUrl,
            'base_price'       => (float) $basePrice,
            'pricing_type'     => $input['pricing_type'] ?? 'fixed',
            'tax_percentage'   => (float) ($input['tax_percentage'] ?? 0),
            'duration_minutes' => $input['duration_minutes'] ?? null,
            'display_order'    => (int) ($input['display_order'] ?? 0),
            'metadata_json'    => $metadataJson,
            'is_active'        => isset($input['is_active']) ? (int) $input['is_active'] : 1,
        ];

        try {
            if ($id) {
                $this->serviceModel->update($id, $payload, $actorId, $reason !== '' ? $reason : null);
                Response::success('Service updated successfully', ['id' => $id]);
            } else {
                $newId = $this->serviceModel->create($payload, $actorId, $reason !== '' ? $reason : 'Initial service price');
                Response::success('Service created successfully', ['id' => $newId], 201);
            }
        } catch (Throwable $e) {
            Response::error('Database error: ' . $e->getMessage(), null, 500);
        }
    }

    public function toggleServiceStatus(array $input): void {
        $id = (int) ($input['id'] ?? 0);
        if ($id <= 0) {
            Response::error('Service ID is required.', null, 400);
            return;
        }
        $this->serviceModel->toggleStatus($id);
        Response::success('Service status updated.');
    }

    public function deleteService(array $input): void {
        $id = (int) ($input['id'] ?? 0);
        if ($id <= 0) {
            Response::error('Service ID is required.', null, 400);
            return;
        }
        $this->serviceModel->softDelete($id);
        Response::success('Service deleted successfully.');
    }

    public function listServicePriceLogs(): void {
        $serviceId = (int) ($_GET['service_id'] ?? 0);
        if ($serviceId <= 0) {
            Response::error('Service ID is required.', null, 400);
            return;
        }
        $logs = $this->serviceModel->getPriceLogs($serviceId);
        Response::success('Price logs loaded', ['logs' => $logs]);
    }
}
