<?php
/**
 * Dedicated PACS REST API Router
 * Path: /CP-APPP/backend/pacs-backend/api/index.php
 * Technology: Core PHP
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

require_once __DIR__ . '/../../app/Helpers/Response.php';
require_once __DIR__ . '/../app/Controllers/PacsController.php';

// Parse JSON payload or form data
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

$pacsController = new PacsController();

function requireMethod(string $expected, string $actual): void {
    if ($expected !== $actual) {
        Response::error('Method not allowed', null, 405);
    }
}

try {
    switch ($action) {
        case 'districts':
            requireMethod('GET', $method);
            $pacsController->getDistricts();
            break;

        case 'tehseels':
            requireMethod('GET', $method);
            $districtId = isset($_GET['district_id']) && $_GET['district_id'] !== '' ? (string)$_GET['district_id'] : null;
            $pacsController->getTehseels($districtId);
            break;

        case 'blocks':
            requireMethod('GET', $method);
            $districtId = isset($_GET['district_id']) && $_GET['district_id'] !== '' ? (string)$_GET['district_id'] : null;
            $tehseelId  = isset($_GET['tehseel_id']) && $_GET['tehseel_id'] !== '' ? (string)$_GET['tehseel_id'] : null;
            $pacsController->getBlocks($districtId, $tehseelId);
            break;

        case 'pacs':
            requireMethod('GET', $method);
            $districtId = isset($_GET['district_id']) && $_GET['district_id'] !== '' ? (string)$_GET['district_id'] : null;
            $blockId    = isset($_GET['block_id']) && $_GET['block_id'] !== '' ? (string)$_GET['block_id'] : null;
            $tehseelId  = isset($_GET['tehseel_id']) && $_GET['tehseel_id'] !== '' ? (string)$_GET['tehseel_id'] : null;
            $pacsController->getPacs($districtId, $blockId, $tehseelId);
            break;

        case 'pacs-society-login':
            requireMethod('POST', $method);
            $pacsController->societyLogin($inputData);
            break;

        case 'pacs-change-password':
            requireMethod('POST', $method);
            $pacsController->changePassword($inputData);
            break;

        case 'pacs-dashboard':
            requireMethod('GET', $method);
            $pacsId = isset($_GET['pacs_id']) && $_GET['pacs_id'] !== '' ? (int)$_GET['pacs_id'] : null;
            $pacsController->getDashboard($pacsId);
            break;

        case 'pacs-update-status':
            requireMethod('POST', $method);
            $pacsController->updateProviderStatus($inputData);
            break;

        default:
            Response::error("Invalid PACS API endpoint: action='{$action}'", null, 404);
            break;
    }
} catch (Throwable $e) {
    Response::error('Internal Server Error: ' . $e->getMessage(), null, 500);
}
