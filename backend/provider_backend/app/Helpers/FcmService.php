<?php
/**
 * Firebase Cloud Messaging (FCM) Service
 * Supports FCM HTTP v1 API with Service Account JSON
 * Fallback to legacy server key if configured
 * Fully safe & non-blocking: never crashes user registration
 */

declare(strict_types=1);

class FcmService {
    private static ?string $cachedAccessToken = null;
    private static int $tokenExpiresAt = 0;
    private static ?string $lastError = null;
    private static ?string $lastMessageName = null;

    public static function getLastError(): ?string {
        return self::$lastError;
    }

    public static function getLastMessageName(): ?string {
        return self::$lastMessageName;
    }

    /**
     * Send push notification to a specific device FCM token
     */
    public static function sendToDevice(string $deviceToken, string $title, string $body, array $data = []): bool {
        $cleanToken = trim($deviceToken);
        if (empty($cleanToken)) {
            self::$lastError = 'Empty device FCM token';
            return false;
        }

        $strData = self::sanitizeData($data);
        $strData['title'] = $title;
        $strData['body']  = $body;
        $strData['click_action'] = 'FLUTTER_NOTIFICATION_CLICK';

        $payload = [
            'token' => $cleanToken,
            'notification' => [
                'title' => $title,
                'body'  => $body,
            ],
            'data'    => $strData,
            'android' => self::buildAndroidConfig(),
            'apns'    => self::buildApnsConfig(),
        ];

        return self::dispatchNotification($payload);
    }

    /**
     * Send push notification to a topic (e.g. 'all_partners', 'admin_alerts')
     */
    public static function sendToTopic(string $topic, string $title, string $body, array $data = []): bool {
        $cleanTopic = ltrim($topic, '/topics/');
        $strData = self::sanitizeData($data);
        $strData['title'] = $title;
        $strData['body']  = $body;
        $strData['click_action'] = 'FLUTTER_NOTIFICATION_CLICK';

        $payload = [
            'topic' => $cleanTopic,
            'notification' => [
                'title' => $title,
                'body'  => $body,
            ],
            'data'    => $strData,
            'android' => self::buildAndroidConfig(),
            'apns'    => self::buildApnsConfig(),
        ];

        return self::dispatchNotification($payload);
    }

    /**
     * Shared status-change notification dispatcher for Admin (Level 2) & PACS (Level 1)
     */
    public static function notifyProviderStatusChange(array $provider, string $status, ?string $reason = null): array {
        $result = ['in_app_saved' => false, 'push_sent' => false, 'push_error' => null];
        try {
            require_once __DIR__ . '/../Models/Notification.php';
            require_once __DIR__ . '/../Models/NotificationTemplate.php';

            $providerId = (int)($provider['id'] ?? 0);
            if ($providerId <= 0) {
                $result['push_error'] = 'Invalid provider id';
                return $result;
            }

            $notifModel = new Notification();
            $tplModel   = new NotificationTemplate();

            $vars = [
                'name'     => $provider['name'] ?? '',
                'category' => $provider['category'] ?? '',
                'city'     => $provider['city'] ?? '',
                'reason'   => ($reason !== null && trim($reason) !== '') ? $reason : 'विवरण की पुनः जांच करें।',
                'status'   => $status,
            ];

            $rendered = null;
            if ($status === 'verified') {
                $rendered = $tplModel->render(
                    'level2_partner_verified',
                    $vars,
                    '🎉 बधाई हो! आपका पार्टनर खाता स्वीकृत हो गया है',
                    "नमस्ते {$vars['name']}, आपके दस्तावेज़ एवं साक्षात्कार स्वीकृत हो चुके हैं। आपका पार्टनर डैशबोर्ड सक्रिय है!"
                );
            } elseif ($status === 'under_review') {
                $rendered = $tplModel->render(
                    'level1_doc_verified',
                    $vars,
                    '📋 समिति दस्तावेज़ सत्यापन पूर्ण (Level 1 Passed)',
                    "नमस्ते {$vars['name']}, प्राथमिक समिति (PACS) स्तर पर आपके मूल दस्तावेज़ों की जांच सफल रही। साक्षात्कार (Level 2) हेतु मुख्य एडमिन द्वारा संपर्क किया जाएगा।"
                );
            } elseif ($status === 'rejected') {
                $rendered = $tplModel->render(
                    'partner_rejected',
                    $vars,
                    '⚠️ आवेदन अस्वीकृत',
                    "नमस्ते {$vars['name']}, आपका आवेदन अस्वीकृत किया गया है। कारण: {$vars['reason']}"
                );
            }

            if ($rendered && $rendered['is_active']) {
                $payload = [
                    'type'        => 'status_update',
                    'status'      => $status,
                    'provider_id' => (string)$providerId,
                ];

                // 1. Save In-App Notification in MySQL
                $notifModel->create($providerId, $rendered['title'], $rendered['body'], 'status_update', $payload);
                $result['in_app_saved'] = true;

                // 2. Send High-Priority FCM Push Notification if partner has device token
                if (!empty($provider['fcm_token'])) {
                    $result['push_sent'] = self::sendToDevice(
                        (string)$provider['fcm_token'],
                        $rendered['title'],
                        $rendered['body'],
                        $payload
                    );
                    if (!$result['push_sent']) {
                        $result['push_error'] = self::$lastError;
                    }
                } else {
                    $result['push_error'] = 'No fcm_token stored for this provider';
                }
            }
        } catch (\Throwable $t) {
            $result['push_error'] = $t->getMessage();
            self::log('notifyProviderStatusChange exception: ' . $t->getMessage());
        }
        return $result;
    }

    private static function buildAndroidConfig(): array {
        return [
            'priority' => 'HIGH',
            'ttl'      => '86400s',
            'notification' => [
                'channel_id'              => 'geenei_high_importance',
                'sound'                   => 'default',
                'default_sound'           => true,
                'default_vibrate_timings' => true,
                'visibility'              => 'PUBLIC',
                'notification_priority'   => 'PRIORITY_HIGH',
                'color'                   => '#FF6A00',
                'click_action'            => 'FLUTTER_NOTIFICATION_CLICK',
            ],
        ];
    }

    private static function buildApnsConfig(): array {
        return [
            'headers' => [
                'apns-priority' => '10',
            ],
            'payload' => [
                'aps' => [
                    'sound' => 'default',
                    'badge' => 1,
                ],
            ],
        ];
    }

    private static function sanitizeData(array $data): array {
        $clean = [];
        foreach ($data as $k => $v) {
            $key = (string)$k;
            if ($key === '') continue;
            $clean[$key] = is_scalar($v) ? (string)$v : (string)json_encode($v, JSON_UNESCAPED_UNICODE);
        }
        return $clean;
    }

    /**
     * Dispatch notification using HTTP v1 or legacy fallback
     */
    private static function dispatchNotification(array $message): bool {
        self::$lastError = null;
        self::$lastMessageName = null;

        $serviceAccount = self::getServiceAccountConfig();

        if ($serviceAccount !== null) {
            return self::sendViaHttpV1($serviceAccount, $message);
        }

        // Check if legacy server key is configured in app.php
        if (defined('FCM_SERVER_KEY') && !empty(constant('FCM_SERVER_KEY'))) {
            return self::sendViaLegacy(constant('FCM_SERVER_KEY'), $message);
        }

        self::$lastError = 'Firebase service account JSON not configured';
        self::log("FCM Notice: Neither Firebase service account JSON nor FCM_SERVER_KEY is configured. Skipping push notification.");
        return false;
    }

    /**
     * Locate Firebase Service Account JSON file in config directory
     */
    private static function getServiceAccountConfig(): ?array {
        $candidateDirs = [
            dirname(__DIR__, 3) . '/config', // backend/config/firebase_service_account.json
            dirname(__DIR__, 2) . '/config',
        ];

        foreach ($candidateDirs as $configDir) {
            if (!is_dir($configDir)) {
                continue;
            }
            $preferredFile = $configDir . '/firebase_service_account.json';
            if (file_exists($preferredFile)) {
                $json = json_decode(file_get_contents($preferredFile), true);
                if (is_array($json) && !empty($json['client_email']) && !empty($json['private_key']) && !empty($json['project_id'])) {
                    return $json;
                }
            }

            // Scan for any service account JSON matching firebase credentials
            $files = glob($configDir . '/*.json') ?: [];
            foreach ($files as $file) {
                $json = json_decode(file_get_contents($file), true);
                if (is_array($json) && !empty($json['client_email']) && !empty($json['private_key']) && !empty($json['project_id'])) {
                    return $json;
                }
            }
        }

        return null;
    }

    /**
     * Send using modern FCM HTTP v1 API
     */
    private static function sendViaHttpV1(array $serviceAccount, array $message): bool {
        $accessToken = self::getOAuth2AccessToken($serviceAccount);
        if (!$accessToken) {
            self::$lastError = self::$lastError ?? 'Failed to obtain OAuth2 access token';
            self::log("FCM Error: Failed to obtain OAuth2 access token.");
            return false;
        }

        $projectId = $serviceAccount['project_id'];
        $url = "https://fcm.googleapis.com/v1/projects/{$projectId}/messages:send";

        $payload = json_encode(['message' => $message], JSON_UNESCAPED_UNICODE);

        $ch = curl_init($url);
        curl_setopt($ch, CURLOPT_POST, true);
        curl_setopt($ch, CURLOPT_POSTFIELDS, $payload);
        curl_setopt($ch, CURLOPT_HTTPHEADER, [
            'Authorization: Bearer ' . $accessToken,
            'Content-Type: application/json; charset=utf-8',
        ]);
        curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
        curl_setopt($ch, CURLOPT_TIMEOUT, 12);
        curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, false);

        $response = curl_exec($ch);
        $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
        $err      = curl_error($ch);
        curl_close($ch);

        if ($err) {
            self::$lastError = "cURL Error: {$err}";
            self::log("FCM HTTP v1 cURL Error: {$err}");
            return false;
        }

        if ($httpCode >= 200 && $httpCode < 300) {
            $decoded = json_decode((string)$response, true);
            self::$lastMessageName = $decoded['name'] ?? null;
            self::log("FCM HTTP v1 Success: " . substr((string)$response, 0, 200));
            return true;
        }

        self::$lastError = "HTTP {$httpCode}: {$response}";
        self::log("FCM HTTP v1 Failed [{$httpCode}]: {$response}");
        return false;
    }

    /**
     * Obtain Google OAuth2 access token from service account private key
     */
    private static function getOAuth2AccessToken(array $sa): ?string {
        if (self::$cachedAccessToken && time() < (self::$tokenExpiresAt - 60)) {
            return self::$cachedAccessToken;
        }

        $now = time();
        $jwtHeader = self::base64UrlEncode(json_encode(['alg' => 'RS256', 'typ' => 'JWT']));
        $jwtClaim = self::base64UrlEncode(json_encode([
            'iss'   => $sa['client_email'],
            'scope' => 'https://www.googleapis.com/auth/firebase.messaging',
            'aud'   => 'https://oauth2.googleapis.com/token',
            'exp'   => $now + 3600,
            'iat'   => $now,
        ]));

        $dataToSign = $jwtHeader . '.' . $jwtClaim;
        $binarySignature = '';

        $privateKey = openssl_pkey_get_private($sa['private_key']);
        if (!$privateKey) {
            self::$lastError = 'Invalid private key in Firebase service account JSON';
            self::log("FCM Error: Invalid private key in service account JSON.");
            return null;
        }

        if (!openssl_sign($dataToSign, $binarySignature, $privateKey, OPENSSL_ALGO_SHA256)) {
            self::$lastError = 'OpenSSL sign failed while creating JWT';
            self::log("FCM Error: OpenSSL sign failed.");
            return null;
        }

        $jwt = $dataToSign . '.' . self::base64UrlEncode($binarySignature);

        $ch = curl_init('https://oauth2.googleapis.com/token');
        curl_setopt($ch, CURLOPT_POST, true);
        curl_setopt($ch, CURLOPT_POSTFIELDS, http_build_query([
            'grant_type' => 'urn:ietf:params:oauth:grant-type:jwt-bearer',
            'assertion'  => $jwt,
        ]));
        curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
        curl_setopt($ch, CURLOPT_TIMEOUT, 12);
        curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, false);

        $response = curl_exec($ch);
        $err = curl_error($ch);
        curl_close($ch);

        if ($err) {
            self::$lastError = "OAuth2 cURL Error: {$err}";
            self::log("FCM OAuth2 cURL Error: {$err}");
            return null;
        }

        $data = json_decode((string)$response, true);
        if (!empty($data['access_token'])) {
            self::$cachedAccessToken = $data['access_token'];
            self::$tokenExpiresAt = $now + (int)($data['expires_in'] ?? 3600);
            return self::$cachedAccessToken;
        }

        self::$lastError = "OAuth2 Token Error: {$response}";
        self::log("FCM OAuth2 Token Error: {$response}");
        return null;
    }

    /**
     * Send via legacy FCM API
     */
    private static function sendViaLegacy(string $serverKey, array $message): bool {
        $url = 'https://fcm.googleapis.com/fcm/send';

        $body = [
            'priority'     => 'high',
            'notification' => array_merge($message['notification'] ?? [], [
                'sound'             => 'default',
                'android_channel_id' => 'geenei_high_importance',
            ]),
            'data'         => $message['data'] ?? [],
        ];

        if (!empty($message['token'])) {
            $body['to'] = $message['token'];
        } elseif (!empty($message['topic'])) {
            $body['to'] = '/topics/' . $message['topic'];
        }

        $ch = curl_init($url);
        curl_setopt($ch, CURLOPT_POST, true);
        curl_setopt($ch, CURLOPT_POSTFIELDS, json_encode($body));
        curl_setopt($ch, CURLOPT_HTTPHEADER, [
            'Authorization: key=' . $serverKey,
            'Content-Type: application/json',
        ]);
        curl_setopt($ch, CURLOPT_RETURNTRANSFER, true);
        curl_setopt($ch, CURLOPT_TIMEOUT, 10);
        curl_setopt($ch, CURLOPT_SSL_VERIFYPEER, false);

        $response = curl_exec($ch);
        $httpCode = curl_getinfo($ch, CURLINFO_HTTP_CODE);
        curl_close($ch);

        if ($httpCode < 200 || $httpCode >= 300) {
            self::$lastError = "Legacy HTTP {$httpCode}: {$response}";
            return false;
        }
        return true;
    }

    private static function base64UrlEncode(string $data): string {
        return rtrim(strtr(base64_encode($data), '+/', '-_'), '=');
    }

    private static function log(string $msg): void {
        $logDir = dirname(__DIR__, 3) . '/logs';
        if (!is_dir($logDir)) {
            @mkdir($logDir, 0755, true);
        }
        @file_put_contents(
            $logDir . '/fcm.log',
            '[' . date('Y-m-d H:i:s') . '] ' . $msg . PHP_EOL,
            FILE_APPEND
        );
    }
}
