<?php
/**
 * Booking Controller (Phase 2 & Phase 3)
 * Path: backend/services_backend/app/Controllers/BookingController.php
 */

declare(strict_types=1);

require_once __DIR__ . '/../Models/Booking.php';
require_once __DIR__ . '/../../../provider_backend/app/Helpers/Response.php';

class BookingController {
    private Booking $bookingModel;

    public function __construct() {
        $this->bookingModel = new Booking();
    }

    public function availableSlots(): void {
        $categoryId = (int) ($_GET['category_id'] ?? 0);
        $lat = (float) ($_GET['latitude'] ?? 26.8467);
        $lng = (float) ($_GET['longitude'] ?? 80.9462);
        $date = trim($_GET['date'] ?? date('Y-m-d'));

        $slots = $this->bookingModel->getAvailableSlots($categoryId, $lat, $lng, $date);
        Response::success('Available slots loaded', ['slots' => $slots, 'date' => $date]);
    }

    public function create(array $input): void {
        $customerId = (int) ($input['customer_id'] ?? 0);
        $categoryId = (int) ($input['category_id'] ?? 0);
        $items = $input['items'] ?? [];

        if ($customerId <= 0 || $categoryId <= 0 || empty($items) || !is_array($items)) {
            Response::error('Customer ID, category ID, and at least one service item are required.', null, 422);
            return;
        }

        try {
            $result = $this->bookingModel->createWithItems($input, $items);
            Response::success('Booking confirmed!', $result, 201);
        } catch (Throwable $e) {
            error_log('Booking create error: ' . $e->getMessage());
            Response::error('Failed to create booking.', null, 500);
        }
    }

    public function listByCustomer(): void {
        $customerId = (int) ($_GET['customer_id'] ?? 0);
        if ($customerId <= 0) {
            Response::error('Customer ID is required.', null, 400);
            return;
        }
        $bookings = $this->bookingModel->getCustomerBookings($customerId);
        Response::success('Bookings loaded', ['bookings' => $bookings]);
    }

    public function detail(): void {
        $bookingId = (int) ($_GET['booking_id'] ?? 0);
        $customerId = (int) ($_GET['customer_id'] ?? 0);
        if ($bookingId <= 0 || $customerId <= 0) {
            Response::error('Booking ID and Customer ID are required.', null, 400);
            return;
        }
        $detail = $this->bookingModel->getBookingDetail($bookingId, $customerId);
        if (!$detail) {
            Response::error('Booking not found.', null, 404);
            return;
        }
        Response::success('Booking detail loaded', ['booking' => $detail]);
    }

    public function payAndReview(array $input): void {
        $bookingId = (int) ($input['booking_id'] ?? 0);
        $customerId = (int) ($input['customer_id'] ?? 0);
        $rating = max(1, min(5, (int) ($input['rating'] ?? 5)));
        $comment = trim($input['comment'] ?? '') ?: null;
        $paymentMethod = in_array($input['payment_method'] ?? 'cash', ['cash', 'upi'], true) ? $input['payment_method'] : 'cash';

        if ($bookingId <= 0 || $customerId <= 0) {
            Response::error('Booking ID and Customer ID are required.', null, 422);
            return;
        }

        $ok = $this->bookingModel->submitReviewAndPay($bookingId, $customerId, $rating, $comment, $paymentMethod);
        if ($ok) {
            Response::success('Payment recorded & review submitted!');
        } else {
            Response::error('Failed to complete payment & review.', null, 500);
        }
    }
}
