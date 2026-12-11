<?php
/**
 * Customer Model
 * Path: backend/services_backend/app/Models/Customer.php
 */

declare(strict_types=1);

require_once __DIR__ . '/../../../config/database.php';

class Customer {
    private mysqli $db;

    public function __construct() {
        $this->db = Database::getConnection();
    }

    public function findByPhoneOrEmail(string $identifier): ?array {
        $stmt = $this->db->prepare("SELECT * FROM customers WHERE phone = ? OR email = ? LIMIT 1");
        $stmt->bind_param("ss", $identifier, $identifier);
        $stmt->execute();
        $row = $stmt->get_result()->fetch_assoc();
        return $row ?: null;
    }

    public function findById(int $id): ?array {
        $stmt = $this->db->prepare("SELECT id, name, phone, email, default_address, latitude, longitude, is_active, created_at FROM customers WHERE id = ? LIMIT 1");
        $stmt->bind_param("i", $id);
        $stmt->execute();
        $row = $stmt->get_result()->fetch_assoc();
        return $row ?: null;
    }

    public function create(string $name, string $phone, ?string $email, string $password): int {
        $hash = password_hash($password, PASSWORD_BCRYPT);
        $stmt = $this->db->prepare("INSERT INTO customers (name, phone, email, password_hash) VALUES (?, ?, ?, ?)");
        $stmt->bind_param("ssss", $name, $phone, $email, $hash);
        $stmt->execute();
        return (int) $this->db->insert_id;
    }

    public function updatePasswordHash(int $id, string $hash): void {
        $stmt = $this->db->prepare("UPDATE customers SET password_hash = ? WHERE id = ?");
        if ($stmt) {
            $stmt->bind_param("si", $hash, $id);
            $stmt->execute();
            $stmt->close();
        }
    }

    public function updateLocation(int $customerId, string $address, float $lat, float $lng): bool {
        $stmt = $this->db->prepare("UPDATE customers SET default_address = ?, latitude = ?, longitude = ? WHERE id = ?");
        $stmt->bind_param("sddi", $address, $lat, $lng, $customerId);
        return $stmt->execute();
    }

    public function getAddresses(int $customerId): array {
        $stmt = $this->db->prepare("SELECT * FROM customer_addresses WHERE customer_id = ? ORDER BY is_default DESC, id DESC");
        $stmt->bind_param("i", $customerId);
        $stmt->execute();
        return $stmt->get_result()->fetch_all(MYSQLI_ASSOC);
    }

    public function addAddress(int $customerId, string $label, string $fullAddress, float $lat, float $lng, bool $isDefault = true): int {
        if ($isDefault) {
            $clr = $this->db->prepare("UPDATE customer_addresses SET is_default = 0 WHERE customer_id = ?");
            $clr->bind_param("i", $customerId);
            $clr->execute();
            $this->updateLocation($customerId, $fullAddress, $lat, $lng);
        }
        $def = $isDefault ? 1 : 0;
        $stmt = $this->db->prepare("INSERT INTO customer_addresses (customer_id, label, full_address, latitude, longitude, is_default) VALUES (?, ?, ?, ?, ?, ?)");
        $stmt->bind_param("issddi", $customerId, $label, $fullAddress, $lat, $lng, $def);
        $stmt->execute();
        return (int) $this->db->insert_id;
    }

    public function selectAddress(int $customerId, int $addressId): ?array {
        $stmt = $this->db->prepare("SELECT * FROM customer_addresses WHERE id = ? AND customer_id = ? LIMIT 1");
        $stmt->bind_param("ii", $addressId, $customerId);
        $stmt->execute();
        $addr = $stmt->get_result()->fetch_assoc();
        if (!$addr) return null;

        $clr = $this->db->prepare("UPDATE customer_addresses SET is_default = 0 WHERE customer_id = ?");
        $clr->bind_param("i", $customerId);
        $clr->execute();

        $set = $this->db->prepare("UPDATE customer_addresses SET is_default = 1 WHERE id = ?");
        $set->bind_param("i", $addressId);
        $set->execute();

        $this->updateLocation($customerId, $addr['full_address'], (float) $addr['latitude'], (float) $addr['longitude']);
        return $addr;
    }

    public function deleteAddress(int $customerId, int $addressId): bool {
        $stmt = $this->db->prepare("DELETE FROM customer_addresses WHERE id = ? AND customer_id = ?");
        $stmt->bind_param("ii", $addressId, $customerId);
        return $stmt->execute();
    }
}
