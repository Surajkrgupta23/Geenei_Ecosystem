<?php
/**
 * Admin Slot & Radius Availability API
 * Path: backend/admin/api/availability.php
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
$action = $_GET['action'] ?? 'check';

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

if ($action === 'categories') {
    $res = $db->query("SELECT id, name FROM categories WHERE status = 1 ORDER BY id ASC");
    $categories = $res ? $res->fetch_all(MYSQLI_ASSOC) : [];
    jsonOut(true, 'Categories loaded', ['categories' => $categories]);
}

if ($action === 'check') {
    $categoryId = (int) ($_GET['category_id'] ?? 0);
    $lat = isset($_GET['latitude']) ? (float) $_GET['latitude'] : 26.8467;
    $lng = isset($_GET['longitude']) ? (float) $_GET['longitude'] : 80.9462;
    $date = trim($_GET['date'] ?? date('Y-m-d'));

    if ($categoryId <= 0) {
        jsonOut(false, 'Category ID is required', [], 422);
    }

    // 1. Fetch Category
    $catStmt = $db->prepare("SELECT id, name FROM categories WHERE id = ? LIMIT 1");
    $catStmt->bind_param('i', $categoryId);
    $catStmt->execute();
    $category = $catStmt->get_result()->fetch_assoc();
    $catStmt->close();

    if (!$category) {
        jsonOut(false, 'Category not found', [], 404);
    }

    // 2. Fetch all providers matching this category/skill + compute Haversine distance
    $provSql = "
        SELECT
            p.id,
            p.name AS full_name,
            p.phone,
            p.category,
            p.verification_status,
            p.is_online,
            p.latitude,
            p.longitude,
            COALESCE(p.service_radius, 15) AS radius_km,
            CASE
                WHEN p.latitude IS NOT NULL AND p.longitude IS NOT NULL THEN
                    (6371 * ACOS(
                        LEAST(1, GREATEST(-1,
                            COS(RADIANS(?)) * COS(RADIANS(p.latitude)) * COS(RADIANS(p.longitude) - RADIANS(?))
                            + SIN(RADIANS(?)) * SIN(RADIANS(p.latitude))
                        ))
                    ))
                ELSE NULL
            END AS distance_km
        FROM providers p
        WHERE p.category LIKE CONCAT('%', ?, '%')
        ORDER BY (distance_km IS NULL) ASC, distance_km ASC, p.id ASC
    ";
    $pStmt = $db->prepare($provSql);
    $pStmt->bind_param('ddds', $lat, $lng, $lat, $category['name']);
    $pStmt->execute();
    $rawProviders = $pStmt->get_result()->fetch_all(MYSQLI_ASSOC);
    $pStmt->close();

    // 3. Fetch active bookings for these providers on the selected date (if bookings table exists)
    $busyMap = [];
    $bookingsTableReady = false;
    $tblCheck = $db->query("SHOW TABLES LIKE 'bookings'");
    if ($tblCheck && $tblCheck->num_rows > 0) {
        $bookingsTableReady = true;
    }

    if ($bookingsTableReady && !empty($rawProviders)) {
        $ids = array_map(fn($p) => (int) $p['id'], $rawProviders);
        $inList = implode(',', $ids);
        $bSql = "
            SELECT provider_id, slot_hour, booking_code, status
            FROM bookings
            WHERE provider_id IN ({$inList})
              AND scheduled_date = ?
              AND status IN ('assigned', 'accepted', 'on_the_way', 'arrived', 'in_progress')
        ";
        $bStmt = $db->prepare($bSql);
        $bStmt->bind_param('s', $date);
        $bStmt->execute();
        $bRows = $bStmt->get_result()->fetch_all(MYSQLI_ASSOC);
        $bStmt->close();

        foreach ($bRows as $b) {
            $pid = (int) $b['provider_id'];
            $hr = (int) $b['slot_hour'];
            $busyMap[$pid][$hr] = [
                'booking_code' => $b['booking_code'],
                'status' => $b['status'],
            ];
        }
    }

    // 4. Evaluate eligibility per provider
    $providers = [];
    $eligibleProviders = [];

    foreach ($rawProviders as $p) {
        $pid = (int) $p['id'];
        $dist = $p['distance_km'] !== null ? round((float) $p['distance_km'], 2) : null;
        $radius = (int) $p['radius_km'];
        $hasLocation = $dist !== null;
        $withinRadius = $hasLocation && ($dist <= $radius);
        $isVerified = ($p['verification_status'] === 'verified');

        $reasons = [];
        if (!$isVerified) {
            $reasons[] = 'Status: ' . $p['verification_status'];
        }
        if (!$hasLocation) {
            $reasons[] = 'Location (lat/lng) missing';
        } elseif (!$withinRadius) {
            $reasons[] = "Outside radius ({$dist} km > {$radius} km)";
        }

        $isEligible = $isVerified && $hasLocation && $withinRadius;
        $bookedHours = isset($busyMap[$pid]) ? array_keys($busyMap[$pid]) : [];

        $item = [
            'id'                  => $pid,
            'full_name'           => $p['full_name'],
            'phone'               => $p['phone'],
            'category'            => $p['category'],
            'verification_status' => $p['verification_status'],
            'is_online'           => (int) $p['is_online'],
            'latitude'            => $p['latitude'] !== null ? (float) $p['latitude'] : null,
            'longitude'           => $p['longitude'] !== null ? (float) $p['longitude'] : null,
            'radius_km'           => $radius,
            'distance_km'         => $dist,
            'within_radius'       => $withinRadius,
            'eligible'            => $isEligible,
            'exclusion_reason'    => empty($reasons) ? null : implode(', ', $reasons),
            'booked_hours'        => $bookedHours,
            'booked_details'      => $busyMap[$pid] ?? new stdClass(),
        ];

        $providers[] = $item;
        if ($isEligible) {
            $eligibleProviders[] = $item;
        }
    }

    // 5. Evaluate hourly slots (9 AM to 7 PM) matching Booking::getAvailableSlots() in IST
    $tz = new DateTimeZone('Asia/Kolkata');
    $nowIst = new DateTime('now', $tz);
    $candidateHours = [9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19];
    $isToday = ($date === $nowIst->format('Y-m-d'));
    $currentHour = (int) $nowIst->format('G');

    $slots = [];
    foreach ($candidateHours as $hour) {
        $isPast = ($isToday && $hour <= $currentHour);
        $freeForHour = [];

        foreach ($eligibleProviders as $ep) {
            if (!in_array($hour, $ep['booked_hours'], true)) {
                $freeForHour[] = [
                    'id'          => $ep['id'],
                    'full_name'   => $ep['full_name'],
                    'distance_km' => $ep['distance_km'],
                    'radius_km'   => $ep['radius_km'],
                ];
            }
        }

        // Already sorted by distance_km ASC from SQL, so index 0 is the exact auto-assign winner
        $slots[] = [
            'hour'                => $hour,
            'is_past'             => $isPast,
            'available_providers' => $isPast ? 0 : count($freeForHour),
            'status'              => $isPast ? 'past' : (count($freeForHour) > 0 ? 'available' : 'full'),
            'auto_assign_winner'  => (!$isPast && !empty($freeForHour)) ? $freeForHour[0] : null,
            'free_providers'      => $isPast ? [] : $freeForHour,
        ];
    }

    jsonOut(true, 'Availability checked', [
        'bookings_table_ready' => $bookingsTableReady,
        'category' => $category,
        'query' => [
            'latitude'  => $lat,
            'longitude' => $lng,
            'date'      => $date,
            'is_today'  => $isToday,
            'server_hour' => $currentHour,
        ],
        'summary' => [
            'total_category_providers' => count($providers),
            'eligible_providers'       => count($eligibleProviders),
            'open_slots'               => count(array_filter($slots, fn($s) => $s['status'] === 'available')),
            'nearest_eligible'         => $eligibleProviders[0] ?? null,
        ],
        'slots'     => $slots,
        'providers' => $providers,
    ]);
}

jsonOut(false, 'Unknown action', [], 400);
