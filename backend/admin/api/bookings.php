<?php
/**
 * Admin Bookings API (Isolated from Service Provider & Geenie App controllers)
 * Path: backend/admin/api/bookings.php
 */

declare(strict_types=1);

session_start();
header('Content-Type: application/json; charset=utf-8');

if (!isset($_SESSION['admin_user'])) {
    http_response_code(401);
    echo json_encode(['success' => false, 'message' => 'Unauthorized']);
    exit;
}

require_once __DIR__ . '/../../config/database.php';

$db = Database::getConnection();
$action = $_GET['action'] ?? 'list';

set_exception_handler(function (Throwable $e) {
    http_response_code(500);
    echo json_encode(['success' => false, 'message' => $e->getMessage()]);
    exit;
});

function jsonOut(bool $success, string $message, array $data = [], int $code = 200): void {
    http_response_code($code);
    echo json_encode(['success' => $success, 'message' => $message, 'data' => $data]);
    exit;
}

if ($action === 'list') {
    $status = trim($_GET['status'] ?? 'all');
    $search = trim($_GET['search'] ?? '');

    $where = [];
    $params = [];
    $types = '';

    $validStatuses = ['pending_assign', 'assigned', 'accepted', 'on_the_way', 'arrived', 'in_progress', 'completed', 'cancelled'];
    if ($status !== 'all' && in_array($status, $validStatuses, true)) {
        $where[] = 'b.status = ?';
        $params[] = $status;
        $types .= 's';
    }

    if ($search !== '') {
        $like = '%' . $search . '%';
        $where[] = '(b.booking_code LIKE ? OR c.full_name LIKE ? OR c.mobile_number LIKE ? OR sp.full_name LIKE ?)';
        $params[] = $like;
        $params[] = $like;
        $params[] = $like;
        $params[] = $like;
        $types .= 'ssss';
    }

    $whereSql = $where ? ('WHERE ' . implode(' AND ', $where)) : '';

    $sql = "
        SELECT
            b.id,
            b.booking_code,
            b.status,
            b.scheduled_date,
            b.slot_hour,
            b.total_amount,
            b.payment_method,
            b.payment_status,
            b.created_at,
            c.full_name AS customer_name,
            c.mobile_number AS customer_phone,
            sp.full_name AS provider_name,
            sp.phone AS provider_phone,
            sc.name AS category_name
        FROM bookings b
        LEFT JOIN customers c ON c.id = b.customer_id
        LEFT JOIN service_providers sp ON sp.id = b.provider_id
        LEFT JOIN service_categories sc ON sc.id = b.category_id
        {$whereSql}
        ORDER BY b.created_at DESC
        LIMIT 200
    ";

    $stmt = $db->prepare($sql);
    if ($types !== '') {
        $stmt->bind_param($types, ...$params);
    }
    $stmt->execute();
    $bookings = $stmt->get_result()->fetch_all(MYSQLI_ASSOC);

    // Status counts for summary cards
    $counts = [
        'all' => 0,
        'pending_assign' => 0,
        'active' => 0,
        'completed' => 0,
        'cancelled' => 0,
    ];
    $countRes = $db->query("SELECT status, COUNT(*) AS cnt FROM bookings GROUP BY status");
    if ($countRes) {
        while ($row = $countRes->fetch_assoc()) {
            $cnt = (int) $row['cnt'];
            $counts['all'] += $cnt;
            $st = $row['status'];
            if ($st === 'pending_assign') {
                $counts['pending_assign'] += $cnt;
            } elseif (in_array($st, ['assigned', 'accepted', 'on_the_way', 'arrived', 'in_progress'], true)) {
                $counts['active'] += $cnt;
            } elseif ($st === 'completed') {
                $counts['completed'] += $cnt;
            } elseif ($st === 'cancelled') {
                $counts['cancelled'] += $cnt;
            }
        }
    }

    jsonOut(true, 'Bookings loaded', ['bookings' => $bookings, 'counts' => $counts]);
}

if ($action === 'detail') {
    $id = (int) ($_GET['id'] ?? 0);
    if ($id <= 0) {
        jsonOut(false, 'Invalid booking ID', [], 400);
    }

    $stmt = $db->prepare("
        SELECT
            b.*,
            c.full_name AS customer_name,
            c.mobile_number AS customer_phone,
            sp.full_name AS provider_name,
            sp.phone AS provider_phone,
            sc.name AS category_name
        FROM bookings b
        LEFT JOIN customers c ON c.id = b.customer_id
        LEFT JOIN service_providers sp ON sp.id = b.provider_id
        LEFT JOIN service_categories sc ON sc.id = b.category_id
        WHERE b.id = ?
        LIMIT 1
    ");
    $stmt->bind_param('i', $id);
    $stmt->execute();
    $booking = $stmt->get_result()->fetch_assoc();

    if (!$booking) {
        jsonOut(false, 'Booking not found', [], 404);
    }

    $itemStmt = $db->prepare("SELECT service_name_snapshot, unit_price_snapshot, tax_percentage_snapshot, quantity, line_total FROM booking_items WHERE booking_id = ?");
    $itemStmt->bind_param('i', $id);
    $itemStmt->execute();
    $booking['items'] = $itemStmt->get_result()->fetch_all(MYSQLI_ASSOC);

    jsonOut(true, 'Booking detail loaded', ['booking' => $booking]);
}

if ($action === 'update_status' && $_SERVER['REQUEST_METHOD'] === 'POST') {
    $input = json_decode(file_get_contents('php://input'), true) ?? [];
    $id = (int) ($input['id'] ?? 0);
    $status = trim($input['status'] ?? '');
    $paymentStatus = trim($input['payment_status'] ?? '');

    $validStatuses = ['pending_assign', 'assigned', 'accepted', 'on_the_way', 'arrived', 'in_progress', 'completed', 'cancelled'];
    if ($id <= 0 || !in_array($status, $validStatuses, true)) {
        jsonOut(false, 'Invalid booking ID or status', [], 422);
    }

    if ($paymentStatus !== '' && in_array($paymentStatus, ['pending', 'paid'], true)) {
        $stmt = $db->prepare("UPDATE bookings SET status = ?, payment_status = ? WHERE id = ?");
        $stmt->bind_param('ssi', $status, $paymentStatus, $id);
    } else {
        $stmt = $db->prepare("UPDATE bookings SET status = ? WHERE id = ?");
        $stmt->bind_param('si', $status, $id);
    }

    if ($stmt->execute()) {
        jsonOut(true, 'Booking updated successfully');
    }
    jsonOut(false, 'Failed to update booking', [], 500);
}

jsonOut(false, 'Unknown action', [], 404);
