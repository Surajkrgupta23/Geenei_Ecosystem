<?php
/**
 * Customer Auth Controller
 * Path: backend/services_backend/app/Controllers/CustomerAuthController.php
 */

declare(strict_types=1);

require_once __DIR__ . '/../Models/Customer.php';
require_once __DIR__ . '/../../../provider_backend/app/Helpers/Response.php';

class CustomerAuthController {
    private Customer $customerModel;

    public function __construct() {
        $this->customerModel = new Customer();
    }

    public function register(array $input): void {
        $name = trim($input['name'] ?? '');
        $phone = trim($input['phone'] ?? '');
        $email = trim($input['email'] ?? '') ?: null;
        $password = $input['password'] ?? '';

        if ($name === '' || $phone === '' || strlen($password) < 4) {
            Response::error('Name, phone, and password (min 4 chars) are required.', null, 422);
            return;
        }

        if ($this->customerModel->findByPhoneOrEmail($phone)) {
            Response::error('Phone number already registered.', null, 409);
            return;
        }

        $id = $this->customerModel->create($name, $phone, $email, $password);
        $customer = $this->customerModel->findById($id);
        Response::success('Customer registered successfully', ['customer' => $customer], 201);
    }

    public function login(array $input): void {
        $identifier = trim($input['identifier'] ?? $input['phone'] ?? '');
        $password = $input['password'] ?? '';

        if ($identifier === '' || $password === '') {
            Response::error('Phone/Email and password are required.', null, 422);
            return;
        }

        $customer = $this->customerModel->findByPhoneOrEmail($identifier);
        if (!$customer) {
            Response::error('Invalid credentials.', null, 401);
            return;
        }

        $stored = (string) ($customer['password_hash'] ?? '');
        $isHashed = str_starts_with($stored, '$2y$') || str_starts_with($stored, '$2a$') || str_starts_with($stored, '$argon2');
        $valid = $isHashed ? password_verify($password, $stored) : ($stored !== '' && hash_equals($stored, $password));
        if (!$valid) {
            Response::error('Invalid credentials.', null, 401);
            return;
        }
        if (!$isHashed) {
            $this->customerModel->updatePasswordHash((int) $customer['id'], password_hash($password, PASSWORD_BCRYPT));
        }

        unset($customer['password_hash']);
        Response::success('Login successful', ['customer' => $customer]);
    }

    public function updateLocation(array $input): void {
        $customerId = (int) ($input['customer_id'] ?? 0);
        $address = trim($input['address'] ?? '');
        $lat = (float) ($input['latitude'] ?? 0);
        $lng = (float) ($input['longitude'] ?? 0);

        if ($customerId <= 0 || $address === '') {
            Response::error('Customer ID and address are required.', null, 422);
            return;
        }

        $this->customerModel->updateLocation($customerId, $address, $lat, $lng);
        Response::success('Location updated successfully');
    }

    public function listAddresses(): void {
        $customerId = (int) ($_GET['customer_id'] ?? 0);
        if ($customerId <= 0) {
            Response::error('Customer ID is required.', null, 400);
            return;
        }
        Response::success('Addresses loaded', ['addresses' => $this->customerModel->getAddresses($customerId)]);
    }

    public function addAddress(array $input): void {
        $customerId = (int) ($input['customer_id'] ?? 0);
        $label = trim($input['label'] ?? 'Home') ?: 'Home';
        $fullAddress = trim($input['full_address'] ?? '');
        $lat = (float) ($input['latitude'] ?? 0);
        $lng = (float) ($input['longitude'] ?? 0);

        if ($customerId <= 0 || $fullAddress === '') {
            Response::error('Customer ID and full address are required.', null, 422);
            return;
        }
        $id = $this->customerModel->addAddress($customerId, $label, $fullAddress, $lat, $lng, true);
        Response::success('Address saved', ['id' => $id], 201);
    }

    public function selectAddress(array $input): void {
        $customerId = (int) ($input['customer_id'] ?? 0);
        $addressId = (int) ($input['address_id'] ?? 0);
        $addr = $this->customerModel->selectAddress($customerId, $addressId);
        if (!$addr) {
            Response::error('Address not found.', null, 404);
            return;
        }
        Response::success('Default address updated', ['address' => $addr]);
    }

    public function deleteAddress(array $input): void {
        $customerId = (int) ($input['customer_id'] ?? 0);
        $addressId = (int) ($input['address_id'] ?? 0);
        $this->customerModel->deleteAddress($customerId, $addressId);
        Response::success('Address deleted');
    }
}
