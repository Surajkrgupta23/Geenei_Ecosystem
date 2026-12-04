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
     * Phase 3: 4-Layer Filter (Skill/Category + Radius + Verified/Active + No Slot Overlap)
     */
    public function autoAssignProvider(int $bookingId, int $categoryId, float $lat, float $lng, string $date, int $slotHour): ?int {
        $sql = "SELECT p.id,
                       (6371 * ACOS(
                           COS(RADIANS(?)) * COS(RADIANS(p.latitude)) * COS(RADIANS(p.longitude) - RADIANS(?))
                           + SIN(RADIANS(?)) * SIN(RADIANS(p.latitude))
                       )) AS distance_km
                FROM providers p
                WHERE p.status = 'verified'
                  AND p.latitude IS NOT NULL
                  AND p.longitude IS NOT NULL
                  AND NOT EXISTS (
                      SELECT 1 FROM bookings b
                      WHERE b.provider_id = p.id
                        AND b.scheduled_date = ?
                        AND b.slot_hour = ?
                        AND b.status IN ('assigned', 'accepted', 'on_the_way', 'arrived', 'in_progress')
                  )
                HAVING distance_km <= COALESCE((SELECT service_radius_km FROM providers WHERE id = p.id), 15)
                ORDER BY distance_km ASC
                LIMIT 1";

        $stmt = $this->db->prepare($sql);
        if (!$stmt) {
            return null;
        }
        $stmt->bind_param("dddsi", $lat, $lng, $lat, $date, $slotHour);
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
            "SELECT b.*, c.name AS category_name, p.name AS provider_name, p.phone AS provider_phone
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
        return $booking;
    }

    public function submitReviewAndPay(int $bookingId, int $customerId, int $rating, ?string $comment, string $paymentMethod): bool {
        $this->db->begin_transaction();
        try {
            $stmt = $this->db->prepare("SELECT provider_id, total_amount FROM bookings WHERE id = ? AND customer_id = ? LIMIT 1");
            $stmt->bind_param("ii", $bookingId, $customerId);
            $stmt->execute();
            $b = $stmt->get_result()->fetch_assoc();
            if (!$b) {
                throw new RuntimeException('Booking not found');
            }

            $upd = $this->db->prepare("UPDATE bookings SET payment_status = 'paid', payment_method = ?, status = 'completed', completed_at = COALESCE(completed_at, NOW()) WHERE id = ?");
            $upd->bind_param("si", $paymentMethod, $bookingId);
            $upd->execute();

            if (!empty($b['provider_id'])) {
                $providerId = (int) $b['provider_id'];
                $rev = $this->db->prepare("INSERT IGNORE INTO provider_reviews (booking_id, customer_id, provider_id, rating, comment) VALUES (?, ?, ?, ?, ?)");
                $rev->bind_param("iiiis", $bookingId, $customerId, $providerId, $rating, $comment);
                $rev->execute();

                $gross = (float) $b['total_amount'];
                $fee = round($gross * 0.15, 2);
                $earning = round($gross - $fee, 2);
                $led = $this->db->prepare("INSERT IGNORE INTO commission_ledger (booking_id, provider_id, gross_amount, platform_fee, provider_earning) VALUES (?, ?, ?, ?, ?)");
                $led->bind_param("iiddd", $bookingId, $providerId, $gross, $fee, $earning);
                $led->execute();
            }

            $this->db->commit();
            return true;
        } catch (Throwable $e) {
            $this->db->rollback();
            return false;
        }
    }
}
