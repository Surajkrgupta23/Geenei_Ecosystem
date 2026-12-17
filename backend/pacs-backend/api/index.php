<?php
/**
 * Dedicated Single-File PACS REST API
 * Uses existing shared backend/config/database.php (no duplicate .env or config needed)
 */

declare(strict_types=1);

ini_set('display_errors', '0');
error_reporting(E_ALL);

header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, PUT, DELETE, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization, X-Requested-With');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(204);
    exit;
}

function jsonOut(bool $success, string $message, $data = null, $errors = null, int $statusCode = 200): void {
    http_response_code($statusCode);
    header('Content-Type: application/json; charset=UTF-8');
    echo json_encode([
        'success' => $success,
        'message' => $message,
        'data'    => $data,
        'errors'  => $errors,
    ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES);
    exit;
}

function requireMethod(string $expected, string $actual): void {
    if ($expected !== $actual) {
        jsonOut(false, 'Method not allowed', null, null, 405);
    }
}

function verifyPassword(string $input, ?string $stored): bool {
    $val = trim((string)($stored ?? ''));
    if ($val === '') {
        return false;
    }
    if (str_starts_with($val, '$2y$') || str_starts_with($val, '$2a$') || str_starts_with($val, '$argon2')) {
        return password_verify($input, $val);
    }
    return hash_equals($val, $input);
}

// Parse JSON or form payload
$contentType = $_SERVER['CONTENT_TYPE'] ?? '';
$inputData = [];
if (stripos($contentType, 'application/json') !== false) {
    $rawInput = file_get_contents('php://input');
    $inputData = json_decode($rawInput, true) ?: [];
} else {
    $inputData = array_merge($_GET, $_POST);
}

$action = $_GET['action'] ?? '';
$method = $_SERVER['REQUEST_METHOD'];

try {
    $dbConfigPath = __DIR__ . '/../../config/database.php';
    if (!file_exists($dbConfigPath)) {
        jsonOut(false, 'Shared database config not found at ../../config/database.php', null, null, 500);
    }
    require_once $dbConfigPath;
    $db = Database::getConnection();

    switch ($action) {
        case 'health':
            requireMethod('GET', $method);
            $tables = ['master_district', 'master_tehseel', 'master_block', 'test2', 'providers', 'provider_documents'];
            $status = [];
            foreach ($tables as $t) {
                $r = $db->query("SHOW TABLES LIKE '{$t}'");
                $status[$t] = ($r && $r->num_rows > 0);
            }
            jsonOut(true, 'PACS backend is healthy', ['tables' => $status]);
            break;

        case 'app-settings':
            if ($method === 'POST') {
                if (session_status() === PHP_SESSION_NONE) {
                    session_start();
                }
                if (!isset($_SESSION['admin_user'])) {
                    jsonOut(false, 'Unauthorized: Admin session required', null, null, 401);
                }

                $sharedAssetsDir = dirname(__DIR__, 2) . '/assets/images';
                if (!is_dir($sharedAssetsDir)) {
                    mkdir($sharedAssetsDir, 0755, true);
                }
                $resizerPath = __DIR__ . '/../../provider_backend/app/Helpers/ImageResizer.php';
                $hasResizer = file_exists($resizerPath);
                if ($hasResizer) {
                    require_once $resizerPath;
                }

                $allowedExts = ['webp', 'png', 'jpg', 'jpeg'];
                $postData = $_POST ?: $inputData;
                if (!empty($_FILES)) {
                    foreach ($_FILES as $key => $file) {
                        if (isset($file['error']) && $file['error'] === UPLOAD_ERR_OK) {
                            $tempSource = $file['tmp_name'];
                            $ext = strtolower(pathinfo($file['name'], PATHINFO_EXTENSION));
                            if (!in_array($ext, $allowedExts, true) || @getimagesize($tempSource) === false) {
                                jsonOut(false, 'Invalid image file uploaded for ' . $key, null, null, 400);
                            }
                            if ($key === 'pacs_app_logo' && $hasResizer) {
                                $filename = 'pacs_app_logo_' . time() . '.webp';
                                ImageResizer::resizeFit($tempSource, $sharedAssetsDir . '/' . $filename, 512, 512);
                            } else {
                                // Preserve exact original width/height & aspect ratio without cropping
                                $safeKey = preg_replace('/[^a-zA-Z0-9_-]/', '', (string) $key) ?: 'asset';
                                $filename = $safeKey . '_' . time() . '.' . $ext;
                                move_uploaded_file($tempSource, $sharedAssetsDir . '/' . $filename);
                            }
                            $postData[$key] = 'assets/images/' . $filename;
                        }
                    }
                }

                $stmt = $db->prepare(
                    "INSERT INTO `app_settings` (`setting_key`, `setting_value`)
                     VALUES (?, ?)
                     ON DUPLICATE KEY UPDATE `setting_value` = VALUES(`setting_value`)"
                );
                foreach ($postData as $key => $val) {
                    if (str_starts_with((string) $key, 'pacs_')) {
                        $sVal = is_string($val) ? $val : json_encode($val);
                        $stmt->bind_param('ss', $key, $sVal);
                        $stmt->execute();
                    }
                }
                jsonOut(true, 'PACS app settings updated', $postData);
            }

            $res = $db->query("SELECT setting_key, setting_value FROM `app_settings`");
            $defaults = [
                'pacs_app_name'        => 'Geenie-PACS',
                'pacs_app_tagline'     => 'प्राथमिक कृषि ऋण सहकारी समिति',
                'pacs_app_logo'        => 'assets/images/pacs_app_logo.png',
                'pacs_login_bg_image'  => 'assets/images/pacs_login_bg.jpg',
                'pacs_outer_bg_image'  => 'assets/images/pacs_outer_bg.jpg',
                'pacs_support_helpline'=> '',
                'pacs_support_email'   => '',
                'pacs_support_whatsapp'=> '',
                'pacs_support_hours'   => '',
            ];
            if ($res) {
                while ($row = $res->fetch_assoc()) {
                    $k = (string) ($row['setting_key'] ?? '');
                    $v = (string) ($row['setting_value'] ?? '');
                    if ($k !== '' && $v !== '' && str_starts_with($k, 'pacs_')) {
                        $defaults[$k] = $v;
                    }
                }
            }
            jsonOut(true, 'PACS app settings loaded', $defaults);
            break;

        case 'districts':
            requireMethod('GET', $method);
            $res = $db->query(
                "SELECT sno AS id, district_name AS name, dist_short_name 
                 FROM master_district 
                 WHERE district_name IS NOT NULL AND district_name != '' 
                 ORDER BY district_name ASC"
            );
            jsonOut(true, 'Districts loaded', $res ? $res->fetch_all(MYSQLI_ASSOC) : []);
            break;

        case 'tehseels':
            requireMethod('GET', $method);
            $districtId = isset($_GET['district_id']) && $_GET['district_id'] !== '' ? (string)$_GET['district_id'] : null;
            if ($districtId !== null) {
                $stmt = $db->prepare(
                    "SELECT sno AS id, tehseel_name AS name, district_id 
                     FROM master_tehseel 
                     WHERE district_id = ? AND tehseel_name IS NOT NULL AND tehseel_name != '' 
                     ORDER BY tehseel_name ASC"
                );
                $stmt->bind_param('s', $districtId);
                $stmt->execute();
                $rows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
                $stmt->close();
                jsonOut(true, 'Tehseels loaded', $rows);
            }
            $res = $db->query(
                "SELECT sno AS id, tehseel_name AS name, district_id 
                 FROM master_tehseel 
                 WHERE tehseel_name IS NOT NULL AND tehseel_name != '' 
                 ORDER BY tehseel_name ASC"
            );
            jsonOut(true, 'Tehseels loaded', $res ? $res->fetch_all(MYSQLI_ASSOC) : []);
            break;

        case 'blocks':
            requireMethod('GET', $method);
            $districtId = isset($_GET['district_id']) && $_GET['district_id'] !== '' ? (string)$_GET['district_id'] : null;
            $tehseelId  = isset($_GET['tehseel_id']) && $_GET['tehseel_id'] !== '' ? (string)$_GET['tehseel_id'] : null;

            if ($districtId !== null && $tehseelId !== null) {
                $stmt = $db->prepare(
                    "SELECT sno AS id, block_name AS name, tehseel_id, district_id 
                     FROM master_block 
                     WHERE district_id = ? AND tehseel_id = ? AND block_name IS NOT NULL AND block_name != '' 
                     ORDER BY block_name ASC"
                );
                $stmt->bind_param('ss', $districtId, $tehseelId);
                $stmt->execute();
                $rows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
                $stmt->close();
                jsonOut(true, 'Blocks loaded', $rows);
            }
            if ($districtId !== null) {
                $stmt = $db->prepare(
                    "SELECT sno AS id, block_name AS name, tehseel_id, district_id 
                     FROM master_block 
                     WHERE district_id = ? AND block_name IS NOT NULL AND block_name != '' 
                     ORDER BY block_name ASC"
                );
                $stmt->bind_param('s', $districtId);
                $stmt->execute();
                $rows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
                $stmt->close();
                jsonOut(true, 'Blocks loaded', $rows);
            }
            $res = $db->query(
                "SELECT sno AS id, block_name AS name, tehseel_id, district_id 
                 FROM master_block 
                 WHERE block_name IS NOT NULL AND block_name != '' 
                 ORDER BY block_name ASC"
            );
            jsonOut(true, 'Blocks loaded', $res ? $res->fetch_all(MYSQLI_ASSOC) : []);
            break;

        case 'pacs':
            requireMethod('GET', $method);
            $districtId = isset($_GET['district_id']) && $_GET['district_id'] !== '' ? (string)$_GET['district_id'] : null;
            $blockId    = isset($_GET['block_id']) && $_GET['block_id'] !== '' ? (string)$_GET['block_id'] : null;
            $tehseelId  = isset($_GET['tehseel_id']) && $_GET['tehseel_id'] !== '' ? (string)$_GET['tehseel_id'] : null;

            $conditions = ["sno > 1", "col4 IS NOT NULL", "col4 != ''", "(is_deleted = 0 OR is_deleted IS NULL)"];

            $params = [];
            $types = '';
            if ($districtId !== null) {
                $conditions[] = "col2 = ?";
                $params[] = $districtId;
                $types .= 's';
            }
            if ($blockId !== null) {
                $conditions[] = "col6 = ?";
                $params[] = $blockId;
                $types .= 's';
            } elseif ($tehseelId !== null) {
                $conditions[] = "col5 = ?";
                $params[] = $tehseelId;
                $types .= 's';
            }

            $whereSql = implode(' AND ', $conditions);
            $sql = "SELECT sno AS id, col4 AS name, col2 AS district_id, col5 AS tehseel_id, col6 AS block_id,
                           col7 AS address, col36 AS pincode, col31 AS sachiv_name, col32 AS contact_no
                    FROM test2
                    WHERE {$whereSql}
                    ORDER BY col4 ASC";

            if (!empty($params)) {
                $stmt = $db->prepare($sql);
                $stmt->bind_param($types, ...$params);
                $stmt->execute();
                $rows = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
                $stmt->close();
                jsonOut(true, 'PACS loaded', $rows);
            }

            $res = $db->query($sql . ' LIMIT 500');
            jsonOut(true, 'PACS loaded', $res ? $res->fetch_all(MYSQLI_ASSOC) : []);
            break;

        case 'pacs-society-login':
            requireMethod('POST', $method);
            $societyId = (int)($inputData['society_id'] ?? 0);
            $password  = trim((string)($inputData['password'] ?? ''));

            if (!$societyId || $password === '') {
                jsonOut(false, 'समिति (Society) और पासवर्ड (Password) दोनों आवश्यक हैं', null, null, 400);
            }

            $stmt = $db->prepare(
                "SELECT sno AS id, col4 AS name, col2 AS district_id, col5 AS tehseel_id, col6 AS block_id,
                        col31 AS sachiv_name, col32 AS contact_no, password
                 FROM test2 WHERE sno = ? LIMIT 1"
            );
            $stmt->bind_param('i', $societyId);
            $stmt->execute();
            $society = $stmt->get_result()->fetch_assoc();
            $stmt->close();

            if (!$society || !verifyPassword($password, $society['password'] ?? null)) {
                jsonOut(false, 'गलत पासवर्ड! कृपया सही पासवर्ड दर्ज करें', null, null, 401);
            }

            unset($society['password']);
            jsonOut(true, 'लॉगिन सफल!', [
                'token'   => bin2hex(random_bytes(24)),
                'society' => $society,
            ]);
            break;

        case 'pacs-change-password':
            requireMethod('POST', $method);
            $societyId       = (int)($inputData['society_id'] ?? 0);
            $currentPassword = trim((string)($inputData['current_password'] ?? ''));
            $newPassword     = trim((string)($inputData['new_password'] ?? ''));

            if (!$societyId || $currentPassword === '' || $newPassword === '') {
                jsonOut(false, 'समिति ID, वर्तमान पासवर्ड और नया पासवर्ड आवश्यक हैं', null, null, 400);
            }
            if (strlen($newPassword) < 4) {
                jsonOut(false, 'नया पासवर्ड कम से कम 4 अक्षरों का होना चाहिए', null, null, 400);
            }

            $stmt = $db->prepare('SELECT sno, password FROM test2 WHERE sno = ? LIMIT 1');
            $stmt->bind_param('i', $societyId);
            $stmt->execute();
            $society = $stmt->get_result()->fetch_assoc();
            $stmt->close();

            if (!$society) {
                jsonOut(false, 'समिति रिकॉर्ड नहीं मिला', null, null, 404);
            }
            if (!verifyPassword($currentPassword, $society['password'] ?? null)) {
                jsonOut(false, 'वर्तमान (पुराना) पासवर्ड गलत है', null, null, 401);
            }

            $hashed = password_hash($newPassword, PASSWORD_DEFAULT);
            $upd = $db->prepare('UPDATE test2 SET password = ? WHERE sno = ?');
            $upd->bind_param('si', $hashed, $societyId);
            $ok = $upd->execute();
            $upd->close();

            if (!$ok) {
                jsonOut(false, 'पासवर्ड अपडेट करने में त्रुटि हुई', null, null, 500);
            }
            jsonOut(true, 'पासवर्ड सफलतापूर्वक बदल दिया गया!', ['society_id' => $societyId]);
            break;

        case 'pacs-dashboard':
            requireMethod('GET', $method);
            $pacsId = isset($_GET['pacs_id']) && $_GET['pacs_id'] !== '' ? (int)$_GET['pacs_id'] : null;

            $whereClause = '';
            $params = [];
            $types = '';
            if ($pacsId !== null && $pacsId > 0) {
                $whereClause = 'WHERE pacs_id = ?';
                $params[] = $pacsId;
                $types = 'i';
            }

            $metricsSql = "SELECT
                COUNT(*) AS total_providers,
                SUM(CASE WHEN DATE(created_at) = CURDATE() THEN 1 ELSE 0 END) AS todays_providers,
                SUM(CASE WHEN verification_status = 'verified' THEN 1 ELSE 0 END) AS verified_providers,
                SUM(CASE WHEN verification_status = 'under_review' THEN 1 ELSE 0 END) AS interview_providers,
                SUM(CASE WHEN verification_status = 'pending_verification' OR verification_status = 'pending' THEN 1 ELSE 0 END) AS pending_providers,
                SUM(CASE WHEN verification_status = 'rejected' THEN 1 ELSE 0 END) AS rejected_providers
            FROM providers {$whereClause}";

            if (!empty($params)) {
                $stmt = $db->prepare($metricsSql);
                $stmt->bind_param($types, ...$params);
                $stmt->execute();
                $metrics = $stmt->get_result()->fetch_assoc() ?: [];
                $stmt->close();
            } else {
                $res = $db->query($metricsSql);
                $metrics = $res ? ($res->fetch_assoc() ?: []) : [];
            }

            $metrics = [
                'total_providers'     => (int)($metrics['total_providers'] ?? 0),
                'todays_providers'    => (int)($metrics['todays_providers'] ?? 0),
                'verified_providers'  => (int)($metrics['verified_providers'] ?? 0),
                'interview_providers' => (int)($metrics['interview_providers'] ?? 0),
                'pending_providers'   => (int)($metrics['pending_providers'] ?? 0),
                'rejected_providers'  => (int)($metrics['rejected_providers'] ?? 0),
                'total_bookings'      => 0,
                'society_commission'  => '₹0.00',
            ];

            $fields = 'id, name, phone, email, category, city, profile_photo, id_type, id_number, id_document, district_name, tehseel_name, block_name, pacs_id, pacs_name, verification_status, rejection_reason, created_at';
            $listSql = "SELECT {$fields} FROM providers {$whereClause} ORDER BY id DESC LIMIT 100";
            if (!empty($params)) {
                $stmt = $db->prepare($listSql);
                $stmt->bind_param($types, ...$params);
                $stmt->execute();
                $providers = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
                $stmt->close();
            } else {
                $res = $db->query($listSql);
                $providers = $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
            }

            if (!empty($providers)) {
                $ids = array_column($providers, 'id');
                $idList = implode(',', array_map('intval', $ids));
                $docRes = $db->query("SELECT * FROM provider_documents WHERE provider_id IN ({$idList}) ORDER BY id ASC");
                $docsByProvider = [];
                if ($docRes) {
                    while ($doc = $docRes->fetch_assoc()) {
                        $docsByProvider[$doc['provider_id']][] = $doc;
                    }
                }
                foreach ($providers as &$p) {
                    $p['documents'] = $docsByProvider[$p['id']] ?? [];
                }
            }

            $society = null;
            if ($pacsId !== null && $pacsId > 0) {
                $socStmt = $db->prepare(
                    'SELECT sno AS id, col4 AS name, col2 AS district_id, col5 AS tehseel_id, col6 AS block_id,
                            col31 AS sachiv_name, col32 AS contact_no
                     FROM test2 WHERE sno = ? LIMIT 1'
                );
                if ($socStmt) {
                    $socStmt->bind_param('i', $pacsId);
                    $socStmt->execute();
                    $society = $socStmt->get_result()->fetch_assoc();
                    $socStmt->close();
                }
            }

            $todaysProviders = [];
            $today = date('Y-m-d');
            foreach ($providers as $pr) {
                if (!empty($pr['created_at']) && date('Y-m-d', strtotime($pr['created_at'])) === $today) {
                    $todaysProviders[] = $pr;
                }
            }

            jsonOut(true, 'PACS dashboard data retrieved', [
                'pacs_id'          => $pacsId,
                'society'          => $society,
                'metrics'          => $metrics,
                'todays_providers' => $todaysProviders,
                'providers'        => $providers,
            ]);
            break;

        case 'pacs-verify-document':
            requireMethod('POST', $method);
            $docId     = (int)($inputData['document_id'] ?? 0);
            $docStatus = trim((string)($inputData['status'] ?? ''));
            $reason    = trim((string)($inputData['reason'] ?? ''));
            $pacsId    = isset($inputData['pacs_id']) && $inputData['pacs_id'] !== '' ? (int)$inputData['pacs_id'] : null;

            if (!$docId || $docStatus === '') {
                jsonOut(false, 'Document ID and status are required', null, null, 400);
            }
            $validDocStatuses = ['pending', 'verified', 'rejected'];
            if (!in_array($docStatus, $validDocStatuses, true)) {
                jsonOut(false, 'Invalid document status', null, null, 400);
            }
            if ($docStatus === 'rejected' && $reason === '') {
                jsonOut(false, 'दस्तावेज़ अस्वीकृत (Reject) करने के लिए कारण दर्ज करें', null, null, 400);
            }

            if ($docStatus === 'pending') {
                $stmt = $db->prepare(
                    'UPDATE provider_documents
                     SET verification_status = ?, rejection_reason = NULL,
                         verified_by_role = NULL, verified_by_id = NULL, verified_at = NULL, updated_at = NOW()
                     WHERE id = ?'
                );
                $stmt->bind_param('si', $docStatus, $docId);
            } else {
                $reasonVal = $docStatus === 'rejected' ? $reason : null;
                $role = 'pacs';
                $stmt = $db->prepare(
                    'UPDATE provider_documents
                     SET verification_status = ?, rejection_reason = ?,
                         verified_by_role = ?, verified_by_id = ?, verified_at = NOW(), updated_at = NOW()
                     WHERE id = ?'
                );
                $stmt->bind_param('sssii', $docStatus, $reasonVal, $role, $pacsId, $docId);
            }

            $ok = $stmt->execute();
            $stmt->close();

            if (!$ok) {
                jsonOut(false, 'दस्तावेज़ स्थिति अपडेट करने में त्रुटि हुई', null, null, 500);
            }
            jsonOut(true, 'दस्तावेज़ स्थिति सफलतापूर्वक अपडेट हुई!', [
                'document_id'         => $docId,
                'verification_status' => $docStatus,
                'rejection_reason'    => $docStatus === 'rejected' ? $reason : null,
            ]);
            break;

        case 'pacs-update-status':
            requireMethod('POST', $method);
            $providerId = (int)($inputData['provider_id'] ?? 0);
            $status     = trim((string)($inputData['status'] ?? ''));
            $reason     = trim((string)($inputData['reason'] ?? ''));

            if (!$providerId || $status === '') {
                jsonOut(false, 'Provider ID and status are required', null, null, 400);
            }

            $validStatuses = ['pending_verification', 'under_review', 'verified', 'rejected'];
            if (!in_array($status, $validStatuses, true)) {
                jsonOut(false, 'Invalid status. Allowed: ' . implode(', ', $validStatuses), null, null, 400);
            }

            // Ensure all uploaded documents are verified before forwarding for interview
            if ($status === 'under_review') {
                $docCheckStmt = $db->prepare(
                    "SELECT COUNT(*) AS unverified_cnt
                     FROM provider_documents
                     WHERE provider_id = ? AND (verification_status IS NULL OR verification_status != 'verified')"
                );
                if ($docCheckStmt) {
                    $docCheckStmt->bind_param('i', $providerId);
                    $docCheckStmt->execute();
                    $row = $docCheckStmt->get_result()->fetch_assoc();
                    $docCheckStmt->close();
                    if ((int)($row['unverified_cnt'] ?? 0) > 0) {
                        jsonOut(false, 'कृपया पहले सभी अपलोड किए गए दस्तावेज़ सत्यापित (Verify) करें!', null, null, 400);
                    }
                }
                if ($reason === '') {
                    jsonOut(false, 'इंटरव्यू हेतु भेजने के लिए रिमार्क (Remark) आवश्यक है', null, null, 400);
                }
            }

            $reasonVal = $reason !== '' ? $reason : null;
            $stmt = $db->prepare('UPDATE providers SET verification_status = ?, rejection_reason = ? WHERE id = ?');
            $stmt->bind_param('ssi', $status, $reasonVal, $providerId);
            $ok = $stmt->execute();
            $stmt->close();

            if (!$ok) {
                jsonOut(false, 'Failed to update status', null, null, 500);
            }
            jsonOut(true, 'Provider status updated successfully', [
                'provider_id' => $providerId,
                'status'      => $status,
            ]);
            break;

        case 'save-fcm-token':
            $pacsId = (int)($inputData['pacs_id'] ?? 0);
            $fcmToken = trim($inputData['fcm_token'] ?? '');
            if ($pacsId <= 0 || $fcmToken === '') {
                jsonOut(false, 'pacs_id and fcm_token are required', null, null, 422);
            }
            $conn = Database::getConnection();
            $colCheck = $conn->query("SHOW COLUMNS FROM `pacs` LIKE 'fcm_token'");
            if ($colCheck && $colCheck->num_rows === 0) {
                $conn->query("ALTER TABLE `pacs` ADD COLUMN `fcm_token` VARCHAR(255) NULL");
            }
            $stmt = $conn->prepare("UPDATE `pacs` SET `fcm_token` = ? WHERE `id` = ?");
            $stmt->bind_param('si', $fcmToken, $pacsId);
            $stmt->execute();
            jsonOut(true, 'FCM token saved');
            break;

        default:
            jsonOut(false, "Invalid PACS API endpoint: action='{$action}'", null, null, 404);
            break;
    }
} catch (Throwable $e) {
    error_log('PACS API error: ' . $e->getMessage());
    jsonOut(false, 'Internal Server Error', null, null, 500);
}
