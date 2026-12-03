<?php
/**
 * Admin Controller
 * Path: backend/app/Controllers/AdminController.php
 * Handles Admin Operations: Partner Verification & Category Management
 */

declare(strict_types=1);

require_once __DIR__ . '/../Models/Provider.php';
require_once __DIR__ . '/../Models/Category.php';
require_once __DIR__ . '/../Helpers/Response.php';

class AdminController {
    private Provider $providerModel;
    private Category $categoryModel;

    public function __construct() {
        $this->providerModel = new Provider();
        $this->categoryModel = new Category();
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
        $status     = trim($input['status'] ?? '');
        $reason     = $input['reason'] ?? null;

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

        $this->providerModel->updateStatus($providerId, $status, $reason);

        require_once __DIR__ . '/../Helpers/FcmService.php';
        $notifResult = FcmService::notifyProviderStatusChange($provider, $status, $reason);

        Response::success("Provider status updated to {$status}", [
            'provider_id'  => $providerId,
            'status'       => $status,
            'push_sent'    => $notifResult['push_sent'],
            'push_error'   => $notifResult['push_error'],
            'in_app_saved' => $notifResult['in_app_saved'],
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
            $newId = $this->categoryModel->create($name, $icon, $description);
            Response::success('Category created successfully', [
                'id'          => $newId,
                'name'        => $name,
                'icon'        => $icon,
                'description' => $description
            ], 201);
        } catch (Throwable $e) {
            Response::error('Failed to create category: ' . $e->getMessage(), null, 400);
        }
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

        $this->categoryModel->delete($id);
        Response::success('Category deleted successfully', ['id' => $id]);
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
}
