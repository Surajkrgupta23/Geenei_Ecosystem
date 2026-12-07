<?php
/**
 * Provider & Dashboard Controller
 * Enforces Verification Approval & Serves Dashboard Data
 * Follows SOP Standards: Section 8, 9, 12
 */

declare(strict_types=1);

require_once __DIR__ . '/../Models/Provider.php';
require_once __DIR__ . '/../Helpers/Response.php';
require_once __DIR__ . '/../../../config/database.php';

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
            'experience_years'    => (int)($provider['experience_years'] ?? 0),
            'city'                => $provider['city'] ?? '',
            'street_address'      => $provider['street_address'] ?? '',
            'pincode'             => $provider['pincode'] ?? '',
            'latitude'            => $provider['latitude'] ?? null,
            'longitude'           => $provider['longitude'] ?? null,
            'service_radius'      => (int)($provider['service_radius'] ?? 15),
            'district_name'       => $provider['district_name'] ?? '',
            'tehseel_name'        => $provider['tehseel_name'] ?? '',
            'block_name'          => $provider['block_name'] ?? '',
            'pacs_name'           => $provider['pacs_name'] ?? '',
            'bank_name'           => $provider['bank_name'] ?? '',
            'account_holder_name' => $provider['account_holder_name'] ?? '',
            'account_number'      => $provider['account_number'] ?? '',
            'ifsc_code'           => $provider['ifsc_code'] ?? '',
            'bank_branch'         => $provider['bank_branch'] ?? '',
            'declaration_accepted'=> (bool)($provider['declaration_accepted'] ?? false),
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
                'category'            => $provider['category'],
                'experience_years'    => (int)($provider['experience_years'] ?? 0),
                'city'                => $provider['city'],
                'street_address'      => $provider['street_address'] ?? '',
                'pincode'             => $provider['pincode'] ?? '',
                'latitude'            => $provider['latitude'] ?? null,
                'longitude'           => $provider['longitude'] ?? null,
                'service_radius'      => (int)($provider['service_radius'] ?? 15),
                'district_name'       => $provider['district_name'] ?? '',
                'pacs_name'           => $provider['pacs_name'] ?? '',
                'profile_photo'       => $provider['profile_photo'] ?? '',
                'bank_name'           => $provider['bank_name'] ?? '',
                'account_holder_name' => $provider['account_holder_name'] ?? '',
                'account_number'      => $provider['account_number'] ?? '',
                'ifsc_code'           => $provider['ifsc_code'] ?? '',
                'bank_branch'         => $provider['bank_branch'] ?? '',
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
     * Decode a base64 image/PDF string and save it to disk, returning the relative asset path.
     */
    private function saveBase64Asset(string $rawData, string $targetDir, string $relativeDir, string $filePrefix): ?string {
        $ext = 'jpg';
        if (preg_match('/^data:(image\/(\w+)|application\/pdf);base64,/', $rawData, $m)) {
            $ext = ($m[1] === 'application/pdf') ? 'pdf' : strtolower($m[2] ?? 'jpg');
            if ($ext === 'jpeg') {
                $ext = 'jpg';
            }
            $rawData = substr($rawData, strpos($rawData, ',') + 1);
        }

        $decoded = base64_decode($rawData, true);
        if ($decoded === false || $decoded === '') {
            return null;
        }

        if (!is_dir($targetDir)) {
            mkdir($targetDir, 0755, true);
        }

        $filename = $filePrefix . '_' . time() . '_' . bin2hex(random_bytes(4)) . '.' . $ext;
        if (file_put_contents($targetDir . $filename, $decoded) === false) {
            return null;
        }

        return rtrim($relativeDir, '/') . '/' . $filename;
    }

    /**
     * Resolve profile photo upload from either base64 payload or multipart $_FILES.
     */
    private function saveProfilePhotoUpload(array $input, array $files): ?string {
        $dir = dirname(__DIR__, 2) . '/uploads/photos/';

        if (!empty($input['profile_photo_base64'])) {
            return $this->saveBase64Asset((string)$input['profile_photo_base64'], $dir, 'uploads/photos', 'photo');
        }

        if (isset($files['profile_photo']) && $files['profile_photo']['error'] === UPLOAD_ERR_OK) {
            if (!is_dir($dir)) {
                mkdir($dir, 0755, true);
            }
            $ext = strtolower(pathinfo((string)$files['profile_photo']['name'], PATHINFO_EXTENSION)) ?: 'jpg';
            $pFilename = 'photo_' . time() . '_' . bin2hex(random_bytes(4)) . '.' . $ext;
            if (move_uploaded_file($files['profile_photo']['tmp_name'], $dir . $pFilename)) {
                return 'uploads/photos/' . $pFilename;
            }
        }

        return null;
    }

    /**
     * Update Logged-in Provider's Profile Photo
     * POST /api?action=update-profile-photo
     */
    public function updateProfilePhoto(array $input, array $files = []): void {
        $provider = $this->authenticate();
        if (!$provider) {
            Response::unauthorized('Invalid or missing authentication session. Please log in.');
            return;
        }

        $profilePhoto = $this->saveProfilePhotoUpload($input, $files);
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
     * Re-Apply for Verification (Allowed ONLY when rejected and attempt_count < max_attempts)
     * POST /api?action=reapply-verification
     */
    public function reapplyVerification(array $input, array $files = []): void {
        $provider = $this->authenticate();
        if (!$provider) {
            Response::unauthorized('Invalid or missing authentication session. Please log in.');
            return;
        }

        $providerId = (int)$provider['id'];
        $rawRemarks = $input['remarks'] ?? ($input['reason'] ?? null);
        $remarks    = ($rawRemarks !== null) ? trim((string)$rawRemarks) : null;
        if ($remarks === '') {
            $remarks = null;
        }

        $newProfilePhoto = $this->saveProfilePhotoUpload($input, $files);

        $rawDocs = $input['documents'] ?? [];
        if (is_string($rawDocs)) {
            $decodedDocs = json_decode($rawDocs, true);
            $rawDocs = is_array($decodedDocs) ? $decodedDocs : [];
        }

        $processedDocs = [];
        if (is_array($rawDocs)) {
            $docsDir = dirname(__DIR__, 2) . '/uploads/docs/';
            foreach ($rawDocs as $idx => $doc) {
                if (!is_array($doc)) continue;
                $docType   = trim((string)($doc['type'] ?? ($doc['document_type'] ?? '')));
                $docNumber = trim((string)($doc['number'] ?? ($doc['document_number'] ?? '')));
                if ($docType === '' || $docNumber === '') continue;

                $docPath = null;
                if (!empty($doc['file_base64'])) {
                    $docPath = $this->saveBase64Asset((string)$doc['file_base64'], $docsDir, 'uploads/docs', 'doc_' . $idx);
                }

                $processedDocs[] = [
                    'type'   => $docType,
                    'number' => $docNumber,
                    'file'   => $docPath,
                ];
            }
        }

        try {
            $reapplyInfo = $this->providerModel->reapplyVerification(
                $providerId,
                $remarks,
                $newProfilePhoto,
                $processedDocs
            );
        } catch (\RuntimeException $e) {
            Response::error($e->getMessage(), [
                'verification_status' => $provider['verification_status'] ?? '',
                'attempt_count'       => (int)($provider['attempt_count'] ?? 1),
                'max_attempts'        => (int)($provider['max_attempts'] ?? 3),
                'remaining_attempts'  => (int)($provider['remaining_attempts'] ?? 0),
                'can_reapply'         => (bool)($provider['can_reapply'] ?? false),
            ], 400);
            return;
        }

        // Notify partner + admin team without failing the re-apply transaction on push hiccups
        try {
            require_once __DIR__ . '/../Models/Notification.php';
            require_once __DIR__ . '/../Helpers/FcmService.php';

            $notifModel = new Notification();
            $title = '🔄 पुनः सत्यापन आवेदन सबमिट हुआ';
            $body  = "प्रयास #{$reapplyInfo['attempt_no']}/{$reapplyInfo['max_attempts']} के लिए आपका आवेदन समीक्षा हेतु सबमिट हो गया है।";
            $notifModel->create($providerId, $title, $body, 'verification_reapplied', [
                'type'        => 'verification_reapplied',
                'provider_id' => (string)$providerId,
                'request_id'  => (string)$reapplyInfo['request_id'],
                'attempt_no'  => (string)$reapplyInfo['attempt_no'],
                'status'      => 'pending_verification',
            ]);

            $name = $provider['name'] ?? 'Partner';
            $city = $provider['city'] ?? '';
            FcmService::sendToTopic(
                'admin_registrations',
                "🔄 पार्टनर पुनः आवेदन (Attempt #{$reapplyInfo['attempt_no']})",
                "{$name}" . ($city !== '' ? " ({$city})" : '') . " ने अस्वीकृति के बाद पुनः सत्यापन आवेदन भेजा है।",
                [
                    'type'        => 'verification_reapplied',
                    'provider_id' => (string)$providerId,
                    'request_id'  => (string)$reapplyInfo['request_id'],
                    'attempt_no'  => (string)$reapplyInfo['attempt_no'],
                ]
            );
        } catch (\Throwable $t) {
            // Non-blocking notification
        }

        $updatedProvider = $this->providerModel->findById($providerId);
        if ($updatedProvider) {
            unset($updatedProvider['password']);
        }

        Response::success(
            "पुनः आवेदन सफलतापूर्वक सबमिट हो गया! (प्रयास #{$reapplyInfo['attempt_no']}/{$reapplyInfo['max_attempts']})",
            [
                'provider'           => $updatedProvider,
                'request_id'         => $reapplyInfo['request_id'],
                'attempt_count'      => $reapplyInfo['attempt_no'],
                'max_attempts'       => $reapplyInfo['max_attempts'],
                'remaining_attempts' => $reapplyInfo['remaining_attempts'],
                'status'             => 'pending_verification',
            ]
        );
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

    /**
     * GET ?action=provider-bookings
     * Returns bookings assigned to the authenticated service provider.
     */
    public function getAssignedBookings(): void {
        $provider = $this->authenticate();
        if (!$provider) {
            Response::unauthorized('Invalid or missing authentication session. Please log in.');
            return;
        }

        $providerId = (int)$provider['id'];
        $db = Database::getConnection();

        $stmt = $db->prepare("
            SELECT
                b.id,
                b.booking_code,
                b.status,
                b.scheduled_date,
                b.slot_hour,
                b.service_address,
                b.latitude,
                b.longitude,
                b.subtotal,
                b.tax_amount,
                b.total_amount,
                b.payment_method,
                b.payment_status,
                b.started_at,
                b.completed_at,
                b.created_at,
                c.name AS customer_name,
                c.phone AS customer_phone,
                sc.name AS category_name
            FROM bookings b
            LEFT JOIN customers c ON c.id = b.customer_id
            LEFT JOIN categories sc ON sc.id = b.category_id
            WHERE b.provider_id = ?
            ORDER BY FIELD(b.status, 'assigned', 'accepted', 'on_the_way', 'arrived', 'in_progress', 'completed', 'cancelled'), b.created_at DESC
            LIMIT 100
        ");
        $stmt->bind_param('i', $providerId);
        $stmt->execute();
        $bookings = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);

        $itemStmt = $db->prepare("SELECT service_name_snapshot, quantity, line_total FROM booking_items WHERE booking_id = ?");
        foreach ($bookings as &$bk) {
            $bId = (int)$bk['id'];
            $itemStmt->bind_param('i', $bId);
            $itemStmt->execute();
            $bk['items'] = $itemStmt->get_result()->fetch_all(MYSQLI_ASSOC);
        }

        Response::success('Assigned bookings loaded', ['bookings' => $bookings]);
    }

    /**
     * POST ?action=provider-booking-action
     * Transitions a booking through: assigned -> accepted -> on_the_way -> arrived -> in_progress (OTP) -> completed (or rejected/cancelled).
     */
    public function updateBookingAction(array $input): void {
        $provider = $this->authenticate();
        if (!$provider) {
            Response::unauthorized('Invalid or missing authentication session. Please log in.');
            return;
        }

        $providerId = (int)$provider['id'];
        $bookingId  = (int)($input['booking_id'] ?? 0);
        $actionType = trim($input['action_type'] ?? '');
        $otp        = trim($input['otp'] ?? '');

        if ($bookingId <= 0 || $actionType === '') {
            Response::error('Booking ID and action_type are required.', null, 422);
            return;
        }

        $db = Database::getConnection();
        $stmt = $db->prepare("SELECT id, status, start_otp FROM bookings WHERE id = ? AND provider_id = ? LIMIT 1");
        $stmt->bind_param('ii', $bookingId, $providerId);
        $stmt->execute();
        $booking = $stmt->get_result()->fetch_assoc();

        if (!$booking) {
            Response::error('Booking not found or not assigned to you.', null, 404);
            return;
        }

        $currentStatus = $booking['status'];
        $transitions = [
            'accept'      => ['from' => 'assigned',    'to' => 'accepted'],
            'reject'      => ['from' => 'assigned',    'to' => 'cancelled'],
            'on_the_way'  => ['from' => 'accepted',    'to' => 'on_the_way'],
            'arrived'     => ['from' => 'on_the_way',  'to' => 'arrived'],
            'start_job'   => ['from' => 'arrived',     'to' => 'in_progress'],
            'complete'    => ['from' => 'in_progress', 'to' => 'completed'],
        ];

        if (!isset($transitions[$actionType])) {
            Response::error('Invalid action_type.', null, 422);
            return;
        }

        $rule = $transitions[$actionType];
        if ($currentStatus !== $rule['from']) {
            Response::error("Cannot perform '{$actionType}' from status '{$currentStatus}'.", null, 422);
            return;
        }

        if ($actionType === 'start_job') {
            if ($otp === '' || $otp !== (string)$booking['start_otp']) {
                Response::error('गलत OTP! कृपया ग्राहक से सही 4-अंकीय OTP पूछें।', null, 422);
                return;
            }
        }

        $newStatus = $rule['to'];
        if ($actionType === 'start_job') {
            $upd = $db->prepare("UPDATE bookings SET status = ?, started_at = NOW() WHERE id = ? AND provider_id = ?");
            $upd->bind_param('sii', $newStatus, $bookingId, $providerId);
        } elseif ($actionType === 'complete') {
            $upd = $db->prepare("UPDATE bookings SET status = ?, completed_at = NOW() WHERE id = ? AND provider_id = ?");
            $upd->bind_param('sii', $newStatus, $bookingId, $providerId);
        } else {
            $upd = $db->prepare("UPDATE bookings SET status = ? WHERE id = ? AND provider_id = ?");
            $upd->bind_param('sii', $newStatus, $bookingId, $providerId);
        }

        if ($upd->execute()) {
            Response::success('Booking status updated', ['status' => $newStatus]);
        } else {
            Response::error('Failed to update booking status.', null, 500);
        }
    }
}
