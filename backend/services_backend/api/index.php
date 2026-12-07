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
