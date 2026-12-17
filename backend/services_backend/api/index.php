<?php
/**
 * Geeni Customer App Backend API Router
 * Path: backend/services_backend/api/index.php
 */

declare(strict_types=1);

header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type, Authorization');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    http_response_code(200);
    exit;
}

require_once __DIR__ . '/../../provider_backend/app/Helpers/Response.php';
require_once __DIR__ . '/../app/Controllers/CustomerAuthController.php';
require_once __DIR__ . '/../app/Controllers/CatalogController.php';
require_once __DIR__ . '/../app/Controllers/BookingController.php';

$action = $_GET['action'] ?? '';
$method = $_SERVER['REQUEST_METHOD'];
$raw = file_get_contents('php://input');
$input = json_decode($raw ?: '[]', true) ?: $_POST;

$authCtrl = new CustomerAuthController();
$catalogCtrl = new CatalogController();
$bookingCtrl = new BookingController();

switch ($action) {
    case 'customer-register':
        $authCtrl->register($input);
        break;
    case 'customer-login':
        $authCtrl->login($input);
        break;
    case 'customer-update-location':
        $authCtrl->updateLocation($input);
        break;
    case 'customer-addresses':
        $authCtrl->listAddresses();
        break;
    case 'customer-add-address':
        $authCtrl->addAddress($input);
        break;
    case 'customer-select-address':
        $authCtrl->selectAddress($input);
        break;
    case 'customer-delete-address':
        $authCtrl->deleteAddress($input);
        break;
    case 'catalog-categories':
        $catalogCtrl->listCategories();
        break;
    case 'catalog-services':
        $catalogCtrl->listServicesByCategory();
        break;
    case 'catalog-banners':
        $catalogCtrl->listBanners();
        break;
    case 'booking-available-slots':
        $bookingCtrl->availableSlots();
        break;
    case 'booking-create':
        $bookingCtrl->create($input);
        break;
    case 'booking-list':
        $bookingCtrl->listByCustomer();
        break;
    case 'booking-detail':
        $bookingCtrl->detail();
        break;
    case 'booking-pay-review':
        $bookingCtrl->payAndReview($input);
        break;
    case 'app-settings':
        $conn = Database::getConnection();
        if ($_SERVER['REQUEST_METHOD'] === 'POST') {
            if (session_status() === PHP_SESSION_NONE) {
                session_start();
            }
            if (!isset($_SESSION['admin_user'])) {
                Response::error('Unauthorized: Admin session required', null, 401);
                break;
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
            $postData = $_POST ?: $input;
            if (!empty($_FILES)) {
                foreach ($_FILES as $key => $file) {
                    if (isset($file['error']) && $file['error'] === UPLOAD_ERR_OK) {
                        $tempSource = $file['tmp_name'];
                        $ext = strtolower(pathinfo($file['name'], PATHINFO_EXTENSION));
                        if (!in_array($ext, $allowedExts, true) || @getimagesize($tempSource) === false) {
                            Response::error('Invalid image file uploaded for ' . $key, null, 400);
                            break 2;
                        }
                        if ($key === 'customer_app_logo' && $hasResizer) {
                            $filename = 'customer_app_logo_' . time() . '.webp';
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

            $stmt = $conn->prepare(
                "INSERT INTO `app_settings` (`setting_key`, `setting_value`)
                 VALUES (?, ?)
                 ON DUPLICATE KEY UPDATE `setting_value` = VALUES(`setting_value`)"
            );
            foreach ($postData as $key => $val) {
                if (str_starts_with((string) $key, 'customer_')) {
                    $sVal = is_string($val) ? $val : json_encode($val);
                    $stmt->bind_param('ss', $key, $sVal);
                    $stmt->execute();
                }
            }
            Response::success('Customer app settings updated', $postData);
            break;
        }

        $res = $conn->query("SELECT setting_key, setting_value FROM `app_settings`");
        $defaults = [
            'customer_app_name'          => 'Geenei',
            'customer_app_tagline'       => 'आपका विश्वसनीय सेवा साथी • Manpower Service Platform',
            'customer_app_logo'          => 'assets/images/app_logo.png',
            'customer_login_bg_image'    => 'assets/images/customer_login_bg.webp',
            'customer_register_bg_image' => 'assets/images/register_bg.webp',
            'customer_support_helpline'  => '',
            'customer_support_email'     => '',
            'customer_support_whatsapp'  => '',
            'customer_support_hours'     => '',
            'customer_terms_text'        => "1. Geenei प्लेटफॉर्म पर दी गई सेवाएं सत्यापित सेवा साथियों द्वारा प्रदान की जाती हैं।\n\n2. बुकिंग कन्फर्म करने के बाद सेवा के समय सही पता और Start OTP साझा करना अनिवार्य है।\n\n3. सेवा शुल्क और GST बुकिंग के समय दिखाए गए रेट कार्ड के अनुसार लागू होंगे।\n\n4. आपका मोबाइल नंबर और लोकेशन केवल सेवा प्रदाता को असाइन करने व लाइव ट्रैकिंग के लिए उपयोग की जाएगी।",
        ];
        if ($res) {
            while ($row = $res->fetch_assoc()) {
                $k = (string) ($row['setting_key'] ?? '');
                $v = (string) ($row['setting_value'] ?? '');
                if ($k !== '' && $v !== '' && str_starts_with($k, 'customer_')) {
                    if (str_contains($v, '/provider_backend/assets/')) {
                        $v = 'assets/' . explode('/provider_backend/assets/', $v, 2)[1];
                    }
                    $defaults[$k] = $v;
                }
            }
        }
        Response::success('Customer app settings loaded', $defaults);
        break;
    case 'media':
        $file = ltrim(str_replace('\\', '/', (string) ($_GET['file'] ?? '')), '/');
        if (!preg_match('#^(assets|uploads)/[A-Za-z0-9_./-]+$#', $file) || str_contains($file, '..')) {
            http_response_code(400);
            exit;
        }
        $baseDir = realpath(__DIR__ . '/../..');
        $fullPath = $baseDir ? realpath($baseDir . '/' . $file) : false;
        if (!$fullPath || !$baseDir || !str_starts_with($fullPath, $baseDir) || !is_file($fullPath)) {
            http_response_code(404);
            exit;
        }
        $mime = mime_content_type($fullPath) ?: 'application/octet-stream';
        header('Content-Type: ' . $mime);
        header('Cache-Control: public, max-age=86400');
        readfile($fullPath);
        exit;
    default:
        Response::error('Unknown action: ' . $action, null, 404);
}
