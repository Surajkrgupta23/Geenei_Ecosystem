<?php
/**
 * Provider & Dashboard Controller
 * Enforces Verification Approval & Serves Dashboard Data
 * Follows SOP Standards: Section 8, 9, 12
 */

declare(strict_types=1);

require_once __DIR__ . '/../Models/Provider.php';
require_once __DIR__ . '/../Helpers/Response.php';
require_once __DIR__ . '/../../config/database.php';

class ProviderController {
    private Provider $providerModel;

    public function __construct() {
        $this->providerModel = new Provider();
    }

    /**
     * Resolve Provider from Bearer Token or Header/Param
     */
    private function authenticate(): ?array {
        $token = null;

        // 1. From Authorization Header (including Apache/Nginx CGI fallbacks)
        $headers = function_exists('getallheaders') ? getallheaders() : [];
        $authHeader = $headers['Authorization']
            ?? ($headers['authorization'] ?? ($_SERVER['HTTP_AUTHORIZATION'] ?? ($_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '')));
        if (preg_match('/Bearer\s+(\S+)/i', (string)$authHeader, $matches)) {
            $token = $matches[1];
        }

        // 2. Fallback to GET or POST param
        if (!$token) {
            $token = $_GET['token'] ?? $_POST['token'] ?? null;
        }

        if (!$token) {
            return null;
        }

        return $this->providerModel->findByToken($token);
    }

    /**
     * Check Live Verification Status
     * GET /api/status
     */
    public function getStatus(): void {
        $provider = $this->authenticate();
        if (!$provider) {
            Response::unauthorized('Invalid or missing authentication session. Please log in.');
            return;
        }

        unset($provider['password']);

        $providerData = array_merge($provider, [
            'provider_id'         => (int)$provider['id'],
            'name'                => $provider['name'] ?? '',
            'phone'               => $provider['phone'] ?? '',
            'email'               => $provider['email'] ?? '',
            'category'            => $provider['category'] ?? '',
            'city'                => $provider['city'] ?? '',
            'service_radius'      => $provider['service_radius'] ?? 15,
            'district_name'       => $provider['district_name'] ?? '',
            'tehseel_name'        => $provider['tehseel_name'] ?? '',
            'block_name'          => $provider['block_name'] ?? '',
            'pacs_name'           => $provider['pacs_name'] ?? '',
            'bank_name'           => $provider['bank_name'] ?? '',
            'account_number'      => $provider['account_number'] ?? '',
            'ifsc_code'           => $provider['ifsc_code'] ?? '',
            'id_type'             => $provider['id_type'] ?? 'Aadhaar Card',
            'id_number'           => $provider['id_number'] ?? '',
            'profile_photo'       => $provider['profile_photo'] ?? '',
            'verification_status' => $provider['verification_status'] ?? 'pending_verification',
            'rejection_reason'    => $provider['rejection_reason'] ?? '',
            'is_verified'         => ($provider['verification_status'] === 'verified'),
            'updated_at'          => $provider['updated_at'] ?? ''
        ]);

        Response::success('Status retrieved successfully', $providerData);
    }

    /**
     * Provider Dashboard (Only accessible when verified)
     * GET /api/dashboard
     */
    public function getDashboard(): void {
        $provider = $this->authenticate();
        if (!$provider) {
            Response::unauthorized('Authentication required to access dashboard.');
            return;
        }

        // Enforce Verification Rule: Only 'verified' providers can access dashboard
        if ($provider['verification_status'] !== 'verified') {
            Response::forbidden("Access restricted. Your account status is '{$provider['verification_status']}'. Waiting for admin verification.");
            return;
        }

        unset($provider['password']);

        // Dashboard Data
        $appName = 'Geenei';
        try {
            $db = Database::getConnection();
            $res = $db->query("SELECT setting_value FROM `app_settings` WHERE `setting_key` = 'app_name' LIMIT 1");
            if ($res && $row = $res->fetch_assoc()) {
                if (!empty($row['setting_value'])) $appName = $row['setting_value'];
            }
        } catch (Throwable $e) {}

        $dashboardData = [
            'welcome_message' => "Thank you for joining {$appName}, we will serve soon",
            'provider'        => [
                'id'            => (int)$provider['id'],
                'name'          => $provider['name'],
                'phone'         => $provider['phone'],
                'email'         => $provider['email'],
                'category'      => $provider['category'],
                'city'          => $provider['city'],
                'service_radius'=> $provider['service_radius'] ?? 15,
                'district_name' => $provider['district_name'] ?? '',
                'pacs_name'     => $provider['pacs_name'] ?? '',
                'profile_photo' => $provider['profile_photo'] ?? '',
                'bank_name'     => $provider['bank_name'] ?? '',
                'account_number'=> $provider['account_number'] ?? '',
                'ifsc_code'     => $provider['ifsc_code'] ?? '',
                'id_type'       => $provider['id_type'] ?? '',
                'id_number'     => $provider['id_number'] ?? '',
                'documents'     => $provider['documents'] ?? [],
                'status'        => $provider['verification_status'],
                'is_online'     => (bool)$provider['is_online']
            ],
            'metrics' => [
                'today_earnings'   => '₹0.00',
                'this_month'       => '₹0.00',
                'completed_jobs'   => 0,
                'active_requests'  => 0,
                'rating'           => 5.0
            ],
            'recent_requests' => []
        ];

        Response::success('Dashboard loaded successfully', $dashboardData);
    }

    /**
     * Get Master Categories for Provider Registration
     * GET /api/categories
     */
    public function getCategories(): void {
        require_once __DIR__ . '/../Models/Category.php';
        $categoryModel = new Category();
        $categories = $categoryModel->getAll(1); // 1 = active only
        Response::success('Categories loaded', $categories);
    }

    /**
     * Update Logged-in Provider's Profile Photo
     * POST /api?action=update-profile-photo
     */
    public function updateProfilePhoto(array $input, array $files = []): void {
        $token = $this->getBearerToken();
        if (!$token) {
            Response::error('Unauthorized. Token missing', null, 401);
            return;
        }

        $provider = $this->providerModel->findByToken($token);
        if (!$provider) {
            Response::error('Invalid or expired token', null, 401);
            return;
        }

        $profilePhoto = null;
        $dir = dirname(__DIR__, 2) . '/uploads/photos/';
        if (!is_dir($dir)) {
            mkdir($dir, 0755, true);
        }

        if (!empty($input['profile_photo_base64'])) {
            $photoData = $input['profile_photo_base64'];
            if (preg_match('/^data:image\/(\w+);base64,/', $photoData)) {
                $photoData = substr($photoData, strpos($photoData, ',') + 1);
            }
            $photoDecoded = base64_decode($photoData);
            if ($photoDecoded !== false) {
                $pFilename = 'photo_' . time() . '_' . bin2hex(random_bytes(4)) . '.jpg';
                file_put_contents($dir . $pFilename, $photoDecoded);
                $profilePhoto = 'uploads/photos/' . $pFilename;
            }
        } elseif (isset($files['profile_photo']) && $files['profile_photo']['error'] === UPLOAD_ERR_OK) {
            $ext = strtolower(pathinfo($files['profile_photo']['name'], PATHINFO_EXTENSION)) ?: 'jpg';
            $pFilename = 'photo_' . time() . '_' . bin2hex(random_bytes(4)) . '.' . $ext;
            if (move_uploaded_file($files['profile_photo']['tmp_name'], $dir . $pFilename)) {
                $profilePhoto = 'uploads/photos/' . $pFilename;
            }
        }

        if (!$profilePhoto) {
            Response::error('फोटो डेटा अमान्य है या अपलोड विफल रहा (Invalid photo data)', null, 400);
            return;
        }

        $this->providerModel->updateProfilePhoto((int)$provider['id'], $profilePhoto);
        $provider['profile_photo'] = $profilePhoto;
        unset($provider['password']);

        Response::success('प्रोफाइल फोटो सफलतापूर्वक अपडेट हुई (Profile photo updated)', [
            'provider'      => $provider,
            'profile_photo' => $profilePhoto
        ]);
    }

    /**
     * Get In-App Notifications for Provider
     * GET /api?action=notifications
     */
    public function getNotifications(): void {
        $provider = $this->authenticate();
        if (!$provider) {
            Response::unauthorized('Invalid or missing authentication session. Please log in.');
            return;
        }

        require_once __DIR__ . '/../Models/Notification.php';
        $notifModel = new Notification();
        $providerId = (int)$provider['id'];

        $notifications = $notifModel->getByProvider($providerId);
        $unreadCount   = $notifModel->getUnreadCount($providerId);

        Response::success('सूचनाएं लोड हो गईं', [
            'unread_count'  => $unreadCount,
            'total'         => count($notifications),
            'notifications' => $notifications,
        ]);
    }

    /**
     * Mark In-App Notification(s) as Read
     * POST /api?action=mark-notification-read
     */
    public function markNotificationRead(array $input): void {
        $provider = $this->authenticate();
        if (!$provider) {
            Response::unauthorized('Invalid or missing authentication session. Please log in.');
            return;
        }

        require_once __DIR__ . '/../Models/Notification.php';
        $notifModel = new Notification();
        $providerId = (int)$provider['id'];
        $notifId    = isset($input['id']) ? (int)$input['id'] : null;

        if ($notifId) {
            $notifModel->markAsRead($notifId, $providerId);
        } else {
            $notifModel->markAllAsRead($providerId);
        }

        $unreadCount = $notifModel->getUnreadCount($providerId);

        Response::success('नोटिफिकेशन पढ़ा हुआ मार्क किया गया', [
            'unread_count' => $unreadCount,
        ]);
    }
}
