<?php
/**
 * REST API Central Router
 * Technology: Core PHP
 * Follows SOP Section 8 & Section 9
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

require_once __DIR__ . '/../app/Helpers/Response.php';
require_once __DIR__ . '/../app/Helpers/ImageResizer.php';
require_once __DIR__ . '/../app/Controllers/AuthController.php';
require_once __DIR__ . '/../app/Controllers/ProviderController.php';
require_once __DIR__ . '/../app/Controllers/AdminController.php';
require_once __DIR__ . '/../app/Models/Location.php';

// Parse JSON payload or multipart form data
$contentType = $_SERVER['CONTENT_TYPE'] ?? '';
$inputData = [];
if (stripos($contentType, 'application/json') !== false) {
    $rawInput = file_get_contents('php://input');
    $inputData = json_decode($rawInput, true) ?: [];
} else {
    $inputData = array_merge($_GET, $_POST);
}

// Router by 'action' parameter
$action = $_GET['action'] ?? '';
$method = $_SERVER['REQUEST_METHOD'];

$authController     = new AuthController();
$providerController = new ProviderController();
$adminController    = new AdminController();
$locationModel      = new Location();

try {
    switch ($action) {
        case 'app_settings':
        case 'settings':
            if ($method === 'GET') {
                $conn = Database::getConnection();
                $res = $conn->query("SELECT setting_key, setting_value FROM `app_settings`");
                $settings = [];
                $baseUrl = ImageResizer::getBaseUrl();
                $rootUrl = preg_replace('#/provider_backend/$#', '/', $baseUrl);
                if ($res) {
                    while ($row = $res->fetch_assoc()) {
                        $val = $row['setting_value'];
                        if (is_string($val)) {
                            $val = str_replace('/provider_backend/assets/', '/assets/', $val);
                            if (str_starts_with($val, 'assets/')) {
                                $val = $rootUrl . $val;
                            }
                        }
                        $settings[$row['setting_key']] = $val;
                    }
                }
                Response::success('Settings retrieved successfully', $settings);
            } elseif ($method === 'POST') {
                if (session_status() === PHP_SESSION_NONE) {
                    session_start();
                }
                if (!isset($_SESSION['admin_user'])) {
                    Response::error('Unauthorized: Admin session required', null, 401);
                }

                $conn = Database::getConnection();
                $settingsDir = dirname(__DIR__, 2) . '/assets/images';
                if (!is_dir($settingsDir)) mkdir($settingsDir, 0755, true);
                $baseUrl = ImageResizer::getBaseUrl();
                $rootUrl = preg_replace('#/provider_backend/$#', '/', $baseUrl);

                // Handle multipart file uploads (strict image validation)
                $allowedExts = ['webp', 'png', 'jpg', 'jpeg'];
                if (!empty($_FILES)) {
                    foreach ($_FILES as $key => $file) {
                        if (isset($file['error']) && $file['error'] === UPLOAD_ERR_OK) {
                            $tempSource = $file['tmp_name'];
                            $ext = strtolower(pathinfo($file['name'], PATHINFO_EXTENSION));
                            if (!in_array($ext, $allowedExts, true) || @getimagesize($tempSource) === false) {
                                Response::error('Invalid image file uploaded for ' . $key, null, 400);
                            }

                            if ($key === 'app_logo') {
                                $filename = 'app_logo_' . time() . '.webp';
                                $targetFile = $settingsDir . '/' . $filename;
                                ImageResizer::resizeFit($tempSource, $targetFile, 512, 512);
                            } elseif ($key === 'login_bg_image' || $key === 'register_bg_image') {
                                // Preserve exact original width/height & aspect ratio without cropping
                                $prefix = $key === 'login_bg_image' ? 'login_bg_' : 'register_bg_';
                                $filename = $prefix . time() . '.' . $ext;
                                $targetFile = $settingsDir . '/' . $filename;
                                move_uploaded_file($tempSource, $targetFile);
                            } else {
                                $safeKey = preg_replace('/[^a-zA-Z0-9_-]/', '', (string) $key) ?: 'asset';
                                $filename = $safeKey . '_' . time() . '.' . $ext;
                                $targetFile = $settingsDir . '/' . $filename;
                                move_uploaded_file($tempSource, $targetFile);
                            }

                            // Store FULL shared assets URL directly in the database
                            $inputData[$key] = $rootUrl . 'assets/images/' . $filename;
                        }
                    }
                }

                $stmt = $conn->prepare("INSERT INTO `app_settings` (`setting_key`, `setting_value`) 
                                       VALUES (?, ?) 
                                       ON DUPLICATE KEY UPDATE `setting_value` = VALUES(`setting_value`)");
                foreach ($inputData as $key => $val) {
                    if ($key !== 'action' && !empty($key)) {
                        $sVal = is_string($val) ? $val : json_encode($val);
                        $stmt->bind_param('ss', $key, $sVal);
                        $stmt->execute();
                    }
                }
                Response::success('Settings updated successfully', $inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'categories':
            if ($method === 'GET') {
                $providerController->getCategories();
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'districts':
            if ($method === 'GET') {
                Response::success('Districts loaded', $locationModel->getDistricts());
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'tehseels':
            if ($method === 'GET') {
                $districtId = $_GET['district_id'] ?? null;
                Response::success('Tehseels loaded', $locationModel->getTehseels($districtId ? (string)$districtId : null));
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'blocks':
            if ($method === 'GET') {
                $districtId = $_GET['district_id'] ?? null;
                $tehseelId  = $_GET['tehseel_id'] ?? null;
                Response::success('Blocks loaded', $locationModel->getBlocks(
                    $districtId ? (string)$districtId : null, 
                    $tehseelId ? (string)$tehseelId : null
                ));
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'pacs':
            if ($method === 'GET') {
                $districtId = $_GET['district_id'] ?? null;
                $blockId    = $_GET['block_id'] ?? null;
                $tehseelId  = $_GET['tehseel_id'] ?? null;
                Response::success('PACS loaded', $locationModel->getPacs(
                    $districtId ? (string)$districtId : null,
                    $blockId ? (string)$blockId : null,
                    $tehseelId ? (string)$tehseelId : null
                ));
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'register':
            if ($method === 'POST') {
                $authController->register($inputData, $_FILES);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'login':
            if ($method === 'POST') {
                $authController->login($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'update-fcm-token':
            if ($method === 'POST') {
                $authController->updateFcmToken($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'status':
            if ($method === 'GET' || $method === 'POST') {
                $providerController->getStatus();
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'dashboard':
            if ($method === 'GET') {
                $providerController->getDashboard();
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'update-profile-photo':
            if ($method === 'POST') {
                $providerController->updateProfilePhoto($inputData, $_FILES);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'reapply-verification':
            if ($method === 'POST') {
                $providerController->reapplyVerification($inputData, $_FILES);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'notifications':
            if ($method === 'GET' || $method === 'POST') {
                $providerController->getNotifications();
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'mark-notification-read':
            if ($method === 'POST') {
                $providerController->markNotificationRead($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'view-photo':
        case 'media':
            if ($method === 'GET') {
                $relPath = $_GET['file'] ?? ($_GET['path'] ?? '');
                $clean = preg_replace('/(\.\.[\/\\\\])+/', '', $relPath);
                $candidates = [
                    dirname(__DIR__) . '/' . ltrim($clean, '/'),
                    dirname(__DIR__, 2) . '/' . ltrim($clean, '/'),
                    dirname(__DIR__) . '/uploads/' . ltrim($clean, '/'),
                    dirname(__DIR__) . '/uploads/photos/' . basename($clean),
                ];
                $found = null;
                foreach ($candidates as $cand) {
                    if (file_exists($cand) && is_file($cand)) {
                        $found = $cand;
                        break;
                    }
                }
                if ($found) {
                    $ext = strtolower(pathinfo($found, PATHINFO_EXTENSION));
                    $mime = match ($ext) {
                        'png' => 'image/png',
                        'gif' => 'image/gif',
                        'webp' => 'image/webp',
                        'pdf' => 'application/pdf',
                        default => 'image/jpeg',
                    };
                    header('Content-Type: ' . $mime);
                    header('Access-Control-Allow-Origin: *');
                    header('Cache-Control: public, max-age=86400');
                    readfile($found);
                    exit;
                } else {
                    Response::error('File not found', null, 404);
                }
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        // ================= ADMIN OPERATIONS (AdminController) =================
        case 'admin-update-status':
            if ($method === 'POST') {
                $adminController->updateProviderStatus($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-verify-document':
            if ($method === 'POST') {
                $adminController->verifyDocument($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-list-providers':
            if ($method === 'GET' || $method === 'POST') {
                $adminController->listProviders();
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-list-categories':
            if ($method === 'GET' || $method === 'POST') {
                $adminController->listCategories();
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-list-services':
            if ($method === 'GET') {
                $adminController->listServices();
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-save-service':
            if ($method === 'POST') {
                $adminController->saveService($_POST ?: $inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-toggle-service':
            if ($method === 'POST') {
                $adminController->toggleServiceStatus($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-delete-service':
            if ($method === 'POST') {
                $adminController->deleteService($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-service-price-logs':
            if ($method === 'GET') {
                $adminController->listServicePriceLogs();
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-add-category':
            if ($method === 'POST') {
                $adminController->addCategory($_POST ?: $inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-update-category':
            if ($method === 'POST') {
                $adminController->updateCategory($_POST ?: $inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-update-category-image':
            if ($method === 'POST') {
                $adminController->updateCategoryImage($_POST ?: $inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-update-category-icon':
            if ($method === 'POST') {
                $adminController->updateCategoryIcon($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-toggle-category':
            if ($method === 'POST') {
                $adminController->toggleCategoryStatus($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-delete-category':
            if ($method === 'POST') {
                $adminController->deleteCategory($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-list-notification-templates':
            if ($method === 'GET' || $method === 'POST') {
                $adminController->listNotificationTemplates();
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-update-notification-template':
            if ($method === 'POST') {
                $adminController->updateNotificationTemplate($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'admin-test-push':
            if ($method === 'POST' || $method === 'GET') {
                $adminController->testPush($inputData);
            } else {
                Response::error('Method not allowed', null, 405);
            }
            break;

        case 'provider-bookings':
            if ($method === 'GET') {
                $providerController->getAssignedBookings();
            } else {
                Response::error('Method Not Allowed', null, 405);
            }
            break;

        case 'provider-booking-action':
            if ($method === 'POST') {
                $providerController->updateBookingAction($inputData);
            } else {
                Response::error('Method Not Allowed', null, 405);
            }
            break;

        default:
            Response::error("Invalid API endpoint: action='{$action}'", null, 404);
            break;
    }
} catch (Throwable $e) {
    Response::error('Internal Server Error: ' . $e->getMessage(), null, 500);
}
