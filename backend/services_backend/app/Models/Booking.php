<?php
/**
 * Booking Model (Phase 2 & Phase 3)
 * Path: backend/services_backend/app/Models/Booking.php
 */

declare(strict_types=1);

require_once __DIR__ . '/../../../config/database.php';

class Booking {
    private mysqli $db;

    public function __construct() {
        $this->db = Database::getConnection();
    }

    /**
     * Create booking with historical price snapshot in booking_items + trigger 4-layer auto-assign.
     */
    public function createWithItems(array $data, array $items): array {
        $this->db->begin_transaction();
        try {
            $subtotal = 0.0;
            $taxAmount = 0.0;
            $resolvedItems = [];

            foreach ($items as $item) {
                $serviceId = (int) ($item['service_id'] ?? 0);
                $qty = max(1, (int) ($item['quantity'] ?? 1));

                $stmt = $this->db->prepare("SELECT id, name, base_price, tax_percentage FROM services WHERE id = ? AND is_active = 1 AND deleted_at IS NULL LIMIT 1");
                $stmt->bind_param("i", $serviceId);
                $stmt->execute();
                $srv = $stmt->get_result()->fetch_assoc();
                if (!$srv) {
                    throw new RuntimeException("Service ID {$serviceId} not available.");
                }

                $unitPrice = (float) $srv['base_price'];
                $taxPct = (float) $srv['tax_percentage'];
                $lineSub = $unitPrice * $qty;
                $lineTax = round($lineSub * ($taxPct / 100), 2);
                $lineTotal = round($lineSub + $lineTax, 2);

                $subtotal += $lineSub;
                $taxAmount += $lineTax;
                $resolvedItems[] = [
                    'service_id' => $serviceId,
                    'name'       => $srv['name'],
                    'unit_price' => $unitPrice,
                    'tax_pct'    => $taxPct,
                    'qty'        => $qty,
                    'line_total' => $lineTotal,
                ];
            }

            $totalAmount = round($subtotal + $taxAmount, 2);
            $bookingCode = 'BK' . date('ymd') . strtoupper(substr(bin2hex(random_bytes(3)), 0, 5));
            $startOtp = (string) random_int(1000, 9999);

            $customerId = (int) $data['customer_id'];
            $categoryId = (int) $data['category_id'];
            $scheduledDate = (string) $data['scheduled_date'];
            $slotHour = (int) $data['slot_hour'];
            $address = (string) $data['service_address'];
            $lat = (float) $data['latitude'];
            $lng = (float) $data['longitude'];
            $paymentMethod = in_array($data['payment_method'] ?? 'cash', ['cash', 'upi'], true) ? $data['payment_method'] : 'cash';

            $stmt = $this->db->prepare(
                "INSERT INTO bookings
                    (booking_code, customer_id, category_id, status, scheduled_date, slot_hour, service_address, latitude, longitude, subtotal, tax_amount, total_amount, start_otp, payment_method)
                 VALUES (?, ?, ?, 'pending_assign', ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)"
            );
            $stmt->bind_param(
                "siisisdddddds",
                $bookingCode,
                $customerId,
                $categoryId,
                $scheduledDate,
                $slotHour,
                $address,
                $lat,
                $lng,
                $subtotal,
                $taxAmount,
                $totalAmount,
                $startOtp,
                $paymentMethod
            );
            $stmt->execute();
            $bookingId = (int) $this->db->insert_id;

            $itemStmt = $this->db->prepare(
                "INSERT INTO booking_items (booking_id, service_id, service_name_snapshot, unit_price_snapshot, tax_percentage_snapshot, quantity, line_total)
                 VALUES (?, ?, ?, ?, ?, ?, ?)"
            );
            foreach ($resolvedItems as $ri) {
                $itemStmt->bind_param(
                    "iisddid",
                    $bookingId,
                    $ri['service_id'],
                    $ri['name'],
                    $ri['unit_price'],
                    $ri['tax_pct'],
                    $ri['qty'],
                    $ri['line_total']
                );
                $itemStmt->execute();
            }

            // Phase 3: Attempt 4-Layer Auto-Assign
            $assignedProviderId = $this->autoAssignProvider($bookingId, $categoryId, $lat, $lng, $scheduledDate, $slotHour);

            $this->db->commit();

            if ($assignedProviderId) {
                $this->notifyAssignedProvider(
                    $assignedProviderId,
                    $bookingId,
                    $bookingCode,
                    $categoryId,
                    $scheduledDate,
                    $slotHour,
                    $totalAmount,
                    $address
                );
            }

            return [
                'booking_id'           => $bookingId,
                'booking_code'         => $bookingCode,
                'status'               => $assignedProviderId ? 'assigned' : 'pending_assign',
                'assigned_provider_id' => $assignedProviderId,
                'start_otp'            => $startOtp,
                'subtotal'             => $subtotal,
                'tax_amount'           => $taxAmount,
                'total_amount'         => $totalAmount,
            ];
        } catch (Throwable $e) {
            $this->db->rollback();
            throw $e;
        }
    }

    /**
     * Check available hourly slots for a category, location, and date
     * 4-Layer Filter: Skill/Category + Provider's `service_radius` + Verified + No Slot Overlap
     */
    public function getAvailableSlots(int $categoryId, float $lat, float $lng, string $date): array {
        $tz = new DateTimeZone('Asia/Kolkata');
        $nowIst = new DateTime('now', $tz);
        $candidateHours = [9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19];
        $isToday = ($date === $nowIst->format('Y-m-d'));
        $currentHour = (int) $nowIst->format('G');

        $slots = [];
        foreach ($candidateHours as $hour) {
            if ($isToday && $hour <= $currentHour) {
                continue;
            }
            $sql = "SELECT COUNT(*) AS cnt FROM (
                        SELECT p.id,
                               (6371 * ACOS(
                                   LEAST(1, GREATEST(-1,
                                       COS(RADIANS(?)) * COS(RADIANS(p.latitude)) * COS(RADIANS(p.longitude) - RADIANS(?))
                                       + SIN(RADIANS(?)) * SIN(RADIANS(p.latitude))
                                   ))
                               )) AS distance_km,
                               COALESCE(p.service_radius, 15) AS radius_km
                        FROM providers p
                        INNER JOIN categories c ON c.id = ?
                        WHERE p.verification_status = 'verified'
                          AND p.latitude IS NOT NULL
                          AND p.longitude IS NOT NULL
                          AND p.category LIKE CONCAT('%', c.name, '%')
                          AND NOT EXISTS (
                              SELECT 1 FROM bookings b
                              WHERE b.provider_id = p.id
                                AND b.scheduled_date = ?
                                AND b.slot_hour = ?
                                AND b.status IN ('assigned', 'accepted', 'on_the_way', 'arrived', 'in_progress')
                          )
                        HAVING distance_km <= radius_km
                    ) AS avail";
            $stmt = $this->db->prepare($sql);
            $availableCount = 0;
            if ($stmt) {
                $stmt->bind_param("dddisi", $lat, $lng, $lat, $categoryId, $date, $hour);
                $stmt->execute();
                $row = $stmt->get_result()->fetch_assoc();
                $availableCount = (int) ($row['cnt'] ?? 0);
                $stmt->close();
            }
            if ($availableCount > 0) {
                $slots[] = [
                    'hour'                => $hour,
                    'available_providers' => $availableCount,
                ];
            }
        }
        return $slots;
    }

    /**
     * Phase 3: 4-Layer Filter (Skill/Category + Radius + Verified + No Slot Overlap)
     */
    public function autoAssignProvider(int $bookingId, int $categoryId, float $lat, float $lng, string $date, int $slotHour): ?int {
        $sql = "SELECT p.id,
                       (6371 * ACOS(
                           LEAST(1, GREATEST(-1,
                               COS(RADIANS(?)) * COS(RADIANS(p.latitude)) * COS(RADIANS(p.longitude) - RADIANS(?))
                               + SIN(RADIANS(?)) * SIN(RADIANS(p.latitude))
                           ))
                       )) AS distance_km,
                       COALESCE(p.service_radius, 15) AS radius_km
                FROM providers p
                INNER JOIN categories c ON c.id = ?
                WHERE p.verification_status = 'verified'
                  AND p.latitude IS NOT NULL
                  AND p.longitude IS NOT NULL
                  AND p.category LIKE CONCAT('%', c.name, '%')
                  AND NOT EXISTS (
                      SELECT 1 FROM bookings b
                      WHERE b.provider_id = p.id
                        AND b.scheduled_date = ?
                        AND b.slot_hour = ?
                        AND b.status IN ('assigned', 'accepted', 'on_the_way', 'arrived', 'in_progress')
                  )
                HAVING distance_km <= radius_km
                ORDER BY distance_km ASC
                LIMIT 1";

        $stmt = $this->db->prepare($sql);
        if (!$stmt) {
            return null;
        }
        $stmt->bind_param("dddisi", $lat, $lng, $lat, $categoryId, $date, $slotHour);
        $stmt->execute();
        $row = $stmt->get_result()->fetch_assoc();

        if ($row && !empty($row['id'])) {
            $providerId = (int) $row['id'];
            $upd = $this->db->prepare("UPDATE bookings SET provider_id = ?, status = 'assigned' WHERE id = ?");
            $upd->bind_param("ii", $providerId, $bookingId);
            $upd->execute();
            return $providerId;
        }
        return null;
    }

    /**
     * Send FCM push notification to the newly allotted provider (non-blocking).
     */
    private function notifyAssignedProvider(
        int $providerId,
        int $bookingId,
        string $bookingCode,
        int $categoryId,
        string $scheduledDate,
        int $slotHour,
        float $totalAmount,
        string $address
    ): void {
        try {
            $stmt = $this->db->prepare(
                "SELECT p.fcm_token, c.name AS category_name
                 FROM providers p
                 LEFT JOIN categories c ON c.id = ?
                 WHERE p.id = ?
                 LIMIT 1"
            );
            if (!$stmt) {
                return;
            }
            $stmt->bind_param("ii", $categoryId, $providerId);
            $stmt->execute();
            $row = $stmt->get_result()->fetch_assoc();
            $stmt->close();

            $fcmToken = trim((string) ($row['fcm_token'] ?? ''));
            if ($fcmToken === '') {
                return;
            }

            $fcmPath = __DIR__ . '/../../../provider_backend/app/Helpers/FcmService.php';
            if (!file_exists($fcmPath)) {
                return;
            }
            require_once $fcmPath;

            $catName = trim((string) ($row['category_name'] ?? 'Service'));
            $h12 = $slotHour % 12 === 0 ? 12 : $slotHour % 12;
            $ampm = $slotHour >= 12 ? 'PM' : 'AM';
            $slotLabel = sprintf('%02d:00 %s', $h12, $ampm);

            $title = "नया काम मिला! (#{$bookingCode})";
            $body = "{$catName} • {$scheduledDate} ({$slotLabel}) • ₹" . number_format($totalAmount, 2) . " — {$address}";

            FcmService::sendToDevice($fcmToken, $title, $body, [
                'type'           => 'new_booking',
                'booking_id'     => (string) $bookingId,
                'booking_code'   => $bookingCode,
                'category_id'    => (string) $categoryId,
                'scheduled_date' => $scheduledDate,
                'slot_hour'      => (string) $slotHour,
                'total_amount'   => (string) $totalAmount,
            ]);
        } catch (Throwable $ignored) {
            // Non-blocking: booking creation stays successful even if push fails
        }
    }

    public function getCustomerBookings(int $customerId): array {
        $stmt = $this->db->prepare(
            "SELECT b.*, c.name AS category_name, c.icon AS category_icon,
                    p.name AS provider_name, p.phone AS provider_phone
             FROM bookings b
             INNER JOIN categories c ON c.id = b.category_id
             LEFT JOIN providers p ON p.id = b.provider_id
             WHERE b.customer_id = ?
             ORDER BY b.id DESC"
        );
        $stmt->bind_param("i", $customerId);
        $stmt->execute();
        return $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    }

    public function getBookingDetail(int $bookingId, int $customerId): ?array {
        $stmt = $this->db->prepare(
            "SELECT b.*, c.name AS category_name, p.name AS provider_name, p.phone AS provider_phone,
                    p.latitude AS provider_home_lat, p.longitude AS provider_home_lng
             FROM bookings b
             INNER JOIN categories c ON c.id = b.category_id
             LEFT JOIN providers p ON p.id = b.provider_id
             WHERE b.id = ? AND b.customer_id = ? LIMIT 1"
        );
        $stmt->bind_param("ii", $bookingId, $customerId);
        $stmt->execute();
        $booking = $stmt->get_result()->fetch_assoc();
        if (!$booking) {
            return null;
        }

        $itemStmt = $this->db->prepare("SELECT * FROM booking_items WHERE booking_id = ?");
        $itemStmt->bind_param("i", $bookingId);
        $itemStmt->execute();
        $booking['items'] = $itemStmt->get_result()->fetch_all(MYSQLI_ASSOC);

        $revStmt = $this->db->prepare("SELECT rating, comment FROM provider_reviews WHERE booking_id = ? LIMIT 1");
        $revStmt->bind_param("i", $bookingId);
        $revStmt->execute();
        $booking['review'] = $revStmt->get_result()->fetch_assoc() ?: null;

        return $booking;
    }

    public function submitReviewAndPay(int $bookingId, int $customerId, int $rating, ?string $comment, string $paymentMethod): bool {
        try {
            $stmt = $this->db->prepare("SELECT provider_id, status FROM bookings WHERE id = ? AND customer_id = ? LIMIT 1");
            $stmt->bind_param("ii", $bookingId, $customerId);
            $stmt->execute();
            $b = $stmt->get_result()->fetch_assoc();
            if (!$b || ($b['status'] ?? '') !== 'completed' || empty($b['provider_id'])) {
                return false;
            }

            $providerId = (int) $b['provider_id'];
            $rev = $this->db->prepare(
                "INSERT INTO provider_reviews (booking_id, customer_id, provider_id, rating, comment)
                 VALUES (?, ?, ?, ?, ?)
                 ON DUPLICATE KEY UPDATE rating = VALUES(rating), comment = VALUES(comment)"
            );
            $rev->bind_param("iiiis", $bookingId, $customerId, $providerId, $rating, $comment);
            $rev->execute();
            return true;
        } catch (Throwable $e) {
            return false;
        }
    }
}
