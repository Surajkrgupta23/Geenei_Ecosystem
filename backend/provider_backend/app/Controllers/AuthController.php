<?php
/**
 * Authentication Controller
 * Handles Service Provider Registration, Password & OTP Login
 * Follows SOP Section 8, 9, 12
 */

declare(strict_types=1);

require_once __DIR__ . '/../Models/Provider.php';
require_once __DIR__ . '/../Models/ProviderDocument.php';
require_once __DIR__ . '/../Helpers/Response.php';

class AuthController {
    private Provider $providerModel;
    private ProviderDocument $documentModel;

    public function __construct() {
        $this->providerModel = new Provider();
        $this->documentModel = new ProviderDocument();
    }

    /**
     * Send OTP for Mobile Login
     * POST /api/send-otp
     */
    public function sendOtp(array $input): void {
        $phone = trim($input['phone'] ?? '');

        if (empty($phone) || !preg_match('/^[0-9]{10}$/', $phone)) {
            Response::validationError([
                'phone' => ['कृपया 10 अंकों का वैध मोबाइल नंबर दर्ज करें (Valid 10-digit mobile required).']
            ]);
            return;
        }

        // Check if provider exists
        $provider = $this->providerModel->findByPhone($phone);
        
        // For development/testing: Fixed OTP is 123456 (or 878786 as shown in design)
        $otp = '123456';

        Response::success('OTP सफलतापूर्वक भेजा गया (OTP sent successfully)', [
            'phone'       => $phone,
            'is_existing' => ($provider !== null),
            'otp_hint'    => $otp // visible for instant testing
        ]);
    }

    /**
     * Verify OTP & Authenticate
     * POST /api/verify-otp
     */
    public function verifyOtp(array $input): void {
        $phone = trim($input['phone'] ?? '');
        $otp   = trim($input['otp'] ?? '');

        if (empty($phone) || empty($otp)) {
            Response::validationError([
                'otp' => ['मोबाइल नंबर और OTP आवश्यक हैं (Phone & OTP required).']
            ]);
            return;
        }

        // Accept standard test OTP '123456' or '878786'
        if ($otp !== '123456' && $otp !== '878786') {
            Response::error('अमान्य OTP! कृपया सही OTP दर्ज करें (Invalid OTP. Try 123456).', null, 400);
            return;
        }

        $provider = $this->providerModel->findByPhone($phone);

        if (!$provider) {
            // New user, redirect to complete registration
            Response::success('OTP सत्यापित! कृपया पार्टनर प्रोफाइल रजिस्ट्रेशन पूरा करें।', [
                'needs_registration' => true,
                'phone'              => $phone
            ]);
            return;
        }

        // Existing provider: generate fresh token
        $token     = bin2hex(random_bytes(32));
        $expiresAt = date('Y-m-d H:i:s', strtotime('+30 days'));
        $this->providerModel->updateToken((int)$provider['id'], $token, $expiresAt);

        unset($provider['password']);
        $provider['auth_token'] = $token;

        Response::success('लॉगिन सफल (Login successful)', [
            'needs_registration' => false,
            'provider'           => $provider,
            'auth_token'         => $token,
            'status'             => $provider['verification_status']
        ]);
    }

    /**
     * Provider Registration
     * POST /api/register
     */
    public function register(array $input, array $files = []): void {
        $errors = [];

        // Validation
        $name     = trim($input['name'] ?? '');
        $phone    = trim($input['phone'] ?? '');
        $email    = trim($input['email'] ?? '');
        $password = $input['password'] ?? '123456';
        $rawCategory = $input['category'] ?? '';
        if (is_array($rawCategory)) {
            $category = implode(', ', array_filter(array_map('trim', $rawCategory)));
        } else {
            $category = trim((string)$rawCategory);
        }
        $city          = trim((string)($input['city'] ?? ''));
        $streetAddress = trim((string)($input['street_address'] ?? ''));
        $pincode       = trim((string)($input['pincode'] ?? ''));

        // Legacy APK fallback: if pincode was appended into city ("..., पिन: 226001"), extract cleanly
        if ($pincode === '' && preg_match('/(?:,\s*)?(?:पिन|pin)\s*:\s*([1-9][0-9]{5})\s*$/iu', $city, $pinMatch)) {
            $pincode = $pinMatch[1];
            $city = trim(preg_replace('/(?:,\s*)?(?:पिन|pin)\s*:\s*[1-9][0-9]{5}\s*$/iu', '', $city) ?? $city);
        }

        $rawLat    = $input['latitude'] ?? null;
        $rawLng    = $input['longitude'] ?? null;
        $latitude  = ($rawLat !== null && $rawLat !== '' && is_numeric($rawLat)) ? round((float)$rawLat, 8) : null;
        $longitude = ($rawLng !== null && $rawLng !== '' && is_numeric($rawLng)) ? round((float)$rawLng, 8) : null;

        if ($latitude !== null && ($latitude < -90 || $latitude > 90)) {
            $errors['latitude'] = ['अमान्य अक्षांश मान (Invalid latitude).'];
        }
        if ($longitude !== null && ($longitude < -180 || $longitude > 180)) {
            $errors['longitude'] = ['अमान्य देशांतर मान (Invalid longitude).'];
        }
        if ($pincode !== '' && !preg_match('/^[1-9][0-9]{5}$/', $pincode)) {
            $errors['pincode'] = ['मान्य 6 अंकों का पिनकोड दर्ज करें (Valid 6-digit Pincode required).'];
        }

        $rawRadius     = (int)($input['service_radius'] ?? 15);
        $serviceRadius = ($rawRadius >= 1 && $rawRadius <= 100) ? $rawRadius : 15;

        $expYears = max(0, min(70, (int)($input['experience_years'] ?? 0)));
        $declarationAccepted = array_key_exists('declaration_accepted', $input)
            ? filter_var($input['declaration_accepted'], FILTER_VALIDATE_BOOLEAN)
            : true;
        $idType   = trim($input['id_type'] ?? 'Aadhar Card');
        $idNumber = trim($input['id_number'] ?? '');

        if (empty($name) || strlen($name) < 2) {
            $errors['name'] = ['पूरा नाम दर्ज करना आवश्यक है (Full name required).'];
        }

        if (empty($phone) || !preg_match('/^[0-9]{10}$/', $phone)) {
            $errors['phone'] = ['10 अंकों का मान्य मोबाइल नंबर दर्ज करें (10-digit mobile required).'];
        }

        if (empty($email) || !filter_var($email, FILTER_VALIDATE_EMAIL)) {
            $errors['email'] = ['मान्य ईमेल पता दर्ज करें (Valid email required).'];
        }

        if (empty($category)) {
            $errors['category'] = ['कृपया अपनी सेवा श्रेणी/स्किल चुनें (Please select service category).'];
        }

        if (empty($city)) {
            $errors['city'] = ['कार्य क्षेत्र / शहर दर्ज करें (City required).'];
        }

        // Bank Details Validation (Required)
        $bankName      = trim($input['bank_name'] ?? '');
        $accHolderName = trim($input['account_holder_name'] ?? '') ?: $name;
        $accNumber     = trim($input['account_number'] ?? '');
        $ifscCode      = strtoupper(trim($input['ifsc_code'] ?? ''));
        $bankBranch    = trim($input['bank_branch'] ?? '');

        if (empty($bankName)) {
            $errors['bank_name'] = ['बैंक का नाम दर्ज करना आवश्यक है (Bank Name required).'];
        }
        if (empty($accNumber) || strlen($accNumber) < 6) {
            $errors['account_number'] = ['मान्य बैंक खाता संख्या दर्ज करें (Valid Account Number required).'];
        }
        if (empty($ifscCode) || strlen($ifscCode) < 8) {
            $errors['ifsc_code'] = ['मान्य IFSC कोड दर्ज करें (Valid IFSC Code required).'];
        }

        // Check if phone or email already registered
        if ($this->providerModel->findByPhone($phone)) {
            $errors['phone'] = ['यह मोबाइल नंबर पहले से पंजीकृत है (Phone already registered).'];
        }

        if ($this->providerModel->findByEmail($email)) {
            $errors['email'] = ['यह ईमेल पहले से पंजीकृत है (Email already registered).'];
        }

        // 1. Handle Profile Photo (Compressed base64 or file upload)
        $profilePhoto = null;
        if (!empty($input['profile_photo_base64'])) {
            $photoData = $input['profile_photo_base64'];
            if (preg_match('/^data:image\/(\w+);base64,/', $photoData)) {
                $photoData = substr($photoData, strpos($photoData, ',') + 1);
            }
            $photoDecoded = base64_decode($photoData);
            if ($photoDecoded !== false) {
                $dir = dirname(__DIR__, 3) . '/uploads/photos/';
                if (!is_dir($dir)) mkdir($dir, 0755, true);
                $pFilename = 'photo_' . time() . '_' . bin2hex(random_bytes(4)) . '.jpg';
                file_put_contents($dir . $pFilename, $photoDecoded);
                $profilePhoto = 'uploads/photos/' . $pFilename;
            }
        } elseif (isset($files['profile_photo']) && $files['profile_photo']['error'] === UPLOAD_ERR_OK) {
            $dir = dirname(__DIR__, 3) . '/uploads/photos/';
            if (!is_dir($dir)) mkdir($dir, 0755, true);
            $ext = strtolower(pathinfo($files['profile_photo']['name'], PATHINFO_EXTENSION));
            $pFilename = 'photo_' . time() . '_' . bin2hex(random_bytes(4)) . '.' . $ext;
            if (move_uploaded_file($files['profile_photo']['tmp_name'], $dir . $pFilename)) {
                $profilePhoto = 'uploads/photos/' . $pFilename;
            }
        }

        // 2. Handle Multiple Dynamic KYC Documents (At least 3 required)
        $rawDocs = $input['documents'] ?? [];
        if (is_string($rawDocs)) {
            $rawDocs = json_decode($rawDocs, true) ?: [];
        }

        $processedDocs = [];
        $docsDir = dirname(__DIR__, 3) . '/uploads/docs/';
        if (!is_dir($docsDir)) mkdir($docsDir, 0755, true);

        foreach ($rawDocs as $idx => $d) {
            $docType   = trim($d['type'] ?? '');
            $docNumber = trim($d['number'] ?? '');
            $docPath   = null;

            if (!empty($d['file_base64'])) {
                $fileData = $d['file_base64'];
                if (preg_match('/^data:(image\/\w+|application\/pdf);base64,/', $fileData)) {
                    $fileData = substr($fileData, strpos($fileData, ',') + 1);
                }
                $fileDecoded = base64_decode($fileData);
                if ($fileDecoded !== false) {
                    $dFilename = 'doc_' . time() . '_' . $idx . '_' . bin2hex(random_bytes(3)) . '.jpg';
                    file_put_contents($docsDir . $dFilename, $fileDecoded);
                    $docPath = 'uploads/docs/' . $dFilename;
                }
            }

            if (!empty($docType) && !empty($docNumber)) {
                $processedDocs[] = [
                    'type'   => $docType,
                    'number' => $docNumber,
                    'file'   => $docPath
                ];
            }
        }

        if (count($processedDocs) < 2) {
            $errors['documents'] = ['कम से कम 2 वैध दस्तावेज़ (आधार कार्ड व पैन कार्ड) जोड़ना आवश्यक है (Aadhaar & PAN Required).'];
        }

        if (empty($profilePhoto)) {
            $errors['profile_photo'] = ['पार्टनर प्रोफाइल फोटो अपलोड करना आवश्यक है (Profile photo required).'];
        }

        if (!$declarationAccepted) {
            $errors['declaration'] = ['पंजीकरण सबमिट करने से पहले घोषणा (Declaration) स्वीकार करना आवश्यक है।'];
        }

        if (!empty($errors)) {
            Response::validationError($errors, 'कृपया सभी आवश्यक फ़ील्ड एवं आधार व पैन कार्ड भरें।');
            return;
        }

        // PACS & Location Foreign Key IDs (Master IDs only)
        $districtId = !empty($input['district_id']) ? $input['district_id'] : null;
        $tehseelId  = !empty($input['tehseel_id']) ? $input['tehseel_id'] : null;
        $blockId    = !empty($input['block_id']) ? $input['block_id'] : null;
        $pacsId     = !empty($input['pacs_id']) ? $input['pacs_id'] : null;
        $fcmToken   = trim($input['fcm_token'] ?? '');

        // Password Storage
        $storedPassword = $password;

        // Secure Authentication Token
        $token     = bin2hex(random_bytes(32));
        $expiresAt = date('Y-m-d H:i:s', strtotime('+30 days'));
        $declAcceptedAt = $declarationAccepted ? date('Y-m-d H:i:s') : null;

        // 1. Create normalized master provider record (all user fields + foreign keys, zero data collapse)
        $providerId = $this->providerModel->create([
            'name'                    => $name,
            'phone'                   => $phone,
            'email'                   => $email,
            'password'                => $storedPassword,
            'category'                => $category,
            'experience_years'        => $expYears,
            'city'                    => $city,
            'street_address'          => $streetAddress !== '' ? $streetAddress : null,
            'pincode'                 => $pincode !== '' ? $pincode : null,
            'latitude'                => $latitude,
            'longitude'               => $longitude,
            'service_radius'          => $serviceRadius,
            'profile_photo'           => $profilePhoto,
            'verification_status'     => 'pending_verification',
            'auth_token'              => $token,
            'fcm_token'               => $fcmToken ?: null,
            'token_expires_at'        => $expiresAt,
            'district_id'             => $districtId,
            'tehseel_id'              => $tehseelId,
            'block_id'                => $blockId,
            'pacs_id'                 => $pacsId,
            'bank_name'               => $bankName,
            'account_holder_name'     => $accHolderName,
            'account_number'          => $accNumber,
            'ifsc_code'               => $ifscCode,
            'bank_branch'             => $bankBranch !== '' ? $bankBranch : null,
            'declaration_accepted'    => $declarationAccepted ? 1 : 0,
            'declaration_accepted_at' => $declAcceptedAt,
        ]);

        // 2. Create Attempt #1 verification request & audit log BEFORE attaching documents
        $requestId = $this->providerModel->createInitialVerificationRequest(
            $providerId,
            'नया पार्टनर रजिस्ट्रेशन सबमिट किया गया',
            [
                'service_radius'       => $serviceRadius,
                'has_gps'              => ($latitude !== null && $longitude !== null),
                'pincode'              => $pincode !== '' ? $pincode : null,
                'declaration_accepted' => $declarationAccepted,
            ]
        );

        // 3. Save each document linked to this attempt (request_id)
        foreach ($processedDocs as $doc) {
            $this->documentModel->addDocument(
                $providerId,
                $doc['type'],
                $doc['number'],
                $doc['file'],
                $requestId
            );
        }

        // 3. Save In-App Notification and Send Firebase Push using Dynamic DB Templates
        try {
            require_once __DIR__ . '/../Models/Notification.php';
            require_once __DIR__ . '/../Models/NotificationTemplate.php';
            require_once __DIR__ . '/../Helpers/FcmService.php';

            $tplModel   = new NotificationTemplate();
            $notifModel = new Notification();

            $vars = [
                'name'     => $name,
                'category' => $category,
                'city'     => $city,
            ];

            // Send Push Notification to assigned PACS (if fcm_token is registered)
            if (!empty($pacsId)) {
                try {
                    require_once __DIR__ . '/../Helpers/FcmService.php';
                    $db = Database::getConnection();
                    $pStmt = $db->prepare("SELECT fcm_token FROM pacs WHERE id = ? LIMIT 1");
                    if ($pStmt) {
                        $pStmt->bind_param('i', $pacsId);
                        $pStmt->execute();
                        $pRow = $pStmt->get_result()->fetch_assoc();
                        if (!empty($pRow['fcm_token'])) {
                            FcmService::sendToDevice(
                                $pRow['fcm_token'],
                                'नया पार्टनर रजिस्ट्रेशन!',
                                "{$name} ({$phone}) ने आपकी समिति में रजिस्ट्रेशन किया है।",
                                ['type' => 'new_partner_registration', 'provider_id' => (string)$providerId]
                            );
                        }
                    }
                } catch (Throwable $e) {}
            }

            // Render Partner Welcome Template from DB
            $partnerTpl = $tplModel->render(
                'registration_submitted',
                $vars,
                '🎉 रजिस्ट्रेशन सफलतापूर्वक सबमिट हुआ!',
                "नमस्ते {$name}, Geenei सेवा साथी में आपका स्वागत है! आपके दस्तावेज़ सत्यापन के लिए जमा हो गए हैं।"
            );

            $notifPayload = [
                'type'        => 'registration_submitted',
                'provider_id' => (string)$providerId,
                'status'      => 'pending_verification',
            ];

            // 3.1 Save In-App Notification in DB
            $notifModel->create(
                $providerId,
                $partnerTpl['title'],
                $partnerTpl['body'],
                'registration_submitted',
                $notifPayload
            );

            // 3.2 Send FCM Push Notification to partner device if active
            if ($partnerTpl['is_active'] && !empty($fcmToken)) {
                FcmService::sendToDevice(
                    $fcmToken,
                    $partnerTpl['title'],
                    $partnerTpl['body'],
                    $notifPayload
                );
            }

            // 3.3 Render Admin Alert Template from DB & Broadcast
            $adminTpl = $tplModel->render(
                'admin_new_registration',
                $vars,
                '📢 नया पार्टनर रजिस्ट्रेशन!',
                "{$name} ({$category}, {$city}) ने सेवा साथी के लिए आवेदन सबमिट किया है।"
            );

            if ($adminTpl['is_active']) {
                FcmService::sendToTopic(
                    'admin_registrations',
                    $adminTpl['title'],
                    $adminTpl['body'],
                    [
                        'type'        => 'new_provider_registration',
                        'provider_id' => (string)$providerId,
                    ]
                );
            }
        } catch (\Throwable $t) {
            // Push notification failure should never block registration
        }

        $provider = $this->providerModel->findById($providerId);
        unset($provider['password']);

        Response::success('रजिस्ट्रेशन सबमिट हो गया! आपका खाता एडमिन सत्यापन के लिए लंबित है।', [
            'provider'   => $provider,
            'auth_token' => $token,
            'status'     => 'pending_verification'
        ], 201);
    }

    /**
     * Provider Password Login
     * POST /api/login
     */
    public function login(array $input): void {
        $loginId  = trim($input['login_id'] ?? ($input['phone'] ?? ''));
        $password = $input['password'] ?? '';

        if (empty($loginId) || empty($password)) {
            Response::validationError([
                'login' => ['मोबाइल नंबर/ईमेल और पासवर्ड आवश्यक हैं।']
            ]);
            return;
        }

        $provider = filter_var($loginId, FILTER_VALIDATE_EMAIL)
            ? $this->providerModel->findByEmail($loginId)
            : $this->providerModel->findByPhone($loginId);

        $passwordValid = ($provider && ($provider['password'] === $password || password_verify($password, $provider['password'])));
        if (!$provider || !$passwordValid) {
            Response::error('अमान्य मोबाइल नंबर/ईमेल या पासवर्ड।', null, 401);
            return;
        }

        $token     = bin2hex(random_bytes(32));
        $expiresAt = date('Y-m-d H:i:s', strtotime('+30 days'));
        $this->providerModel->updateToken((int)$provider['id'], $token, $expiresAt);

        $fcmToken = trim((string)($input['fcm_token'] ?? ''));
        if ($fcmToken !== '') {
            $this->providerModel->updateFcmToken((int)$provider['id'], $fcmToken);
            $provider['fcm_token'] = $fcmToken;
        }

        unset($provider['password']);
        $provider['auth_token'] = $token;

        Response::success('लॉगिन सफल', [
            'provider'   => $provider,
            'auth_token' => $token,
            'status'     => $provider['verification_status']
        ]);
    }

    /**
     * Update Provider FCM Device Token
     * POST /api/update-fcm-token
     */
    public function updateFcmToken(array $input): void {
        $headers = function_exists('getallheaders') ? getallheaders() : [];
        $authHeader = $headers['Authorization']
            ?? ($headers['authorization'] ?? ($_SERVER['HTTP_AUTHORIZATION'] ?? ($_SERVER['REDIRECT_HTTP_AUTHORIZATION'] ?? '')));
        $token = '';
        if (preg_match('/Bearer\s+(\S+)/i', (string)$authHeader, $matches)) {
            $token = $matches[1];
        }
        if ($token === '') {
            $token = trim((string)($input['token'] ?? ($_GET['token'] ?? '')));
        }

        if (empty($token)) {
            Response::error('अनधिकृत अनुरोध (Unauthorized)', null, 401);
            return;
        }

        $provider = $this->providerModel->findByToken($token);
        if (!$provider) {
            Response::error('अमान्य टोकन (Invalid Token)', null, 401);
            return;
        }

        $fcmToken = trim($input['fcm_token'] ?? '');
        if (empty($fcmToken)) {
            Response::validationError(['fcm_token' => ['FCM टोकन आवश्यक है']]);
            return;
        }

        $this->providerModel->updateFcmToken((int)$provider['id'], $fcmToken);
        Response::success('FCM टोकन सफलतापूर्वक अपडेट हो गया।', ['fcm_token' => $fcmToken]);
    }
}
