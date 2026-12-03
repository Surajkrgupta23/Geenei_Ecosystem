<?php
/**
 * PACS Controller
 * Handles all PACS Portal & App API operations:
 * Locations, Society Auth, Dashboard Metrics & Provider Verification
 */

declare(strict_types=1);

require_once __DIR__ . '/../Models/PacsModel.php';
require_once __DIR__ . '/../../../app/Models/Location.php';
require_once __DIR__ . '/../../../app/Models/Provider.php';
require_once __DIR__ . '/../../../app/Helpers/Response.php';

class PacsController {
    private PacsModel $pacsModel;
    private Location $locationModel;
    private Provider $providerModel;

    public function __construct() {
        $this->pacsModel     = new PacsModel();
        $this->locationModel = new Location();
        $this->providerModel = new Provider();
    }

    public function getDistricts(): void {
        Response::success('Districts loaded', $this->locationModel->getDistricts());
    }

    public function getTehseels(?string $districtId): void {
        Response::success('Tehseels loaded', $this->locationModel->getTehseels($districtId));
    }

    public function getBlocks(?string $districtId, ?string $tehseelId): void {
        Response::success('Blocks loaded', $this->locationModel->getBlocks($districtId, $tehseelId));
    }

    public function getPacs(?string $districtId, ?string $blockId, ?string $tehseelId): void {
        Response::success('PACS loaded', $this->locationModel->getPacs($districtId, $blockId, $tehseelId));
    }

    /**
     * Society Login
     * POST ?action=pacs-society-login
     */
    public function societyLogin(array $inputData): void {
        $societyId = (int)($inputData['society_id'] ?? 0);
        $password  = trim((string)($inputData['password'] ?? ''));

        if (!$societyId || empty($password)) {
            Response::error('समिति (Society) और पासवर्ड (Password) दोनों आवश्यक हैं', null, 400);
            return;
        }

        $society = $this->pacsModel->authenticateSociety($societyId, $password);
        if ($society) {
            $token = bin2hex(random_bytes(24));
            Response::success('लॉगिन सफल!', [
                'token'   => $token,
                'society' => $society
            ]);
            return;
        }

        Response::unauthorized('गलत पासवर्ड! कृपया सही पासवर्ड दर्ज करें (डिफ़ॉल्ट: 123456)');
    }

    /**
     * Change Society Password
     * POST ?action=pacs-change-password
     */
    public function changePassword(array $inputData): void {
        $societyId       = (int)($inputData['society_id'] ?? 0);
        $currentPassword = trim((string)($inputData['current_password'] ?? ''));
        $newPassword     = trim((string)($inputData['new_password'] ?? ''));

        if (!$societyId || $currentPassword === '' || $newPassword === '') {
            Response::error('समिति ID, वर्तमान पासवर्ड और नया पासवर्ड आवश्यक हैं', null, 400);
            return;
        }

        if (strlen($newPassword) < 4) {
            Response::error('नया पासवर्ड कम से कम 4 अक्षरों का होना चाहिए', null, 400);
            return;
        }

        $result = $this->pacsModel->changeSocietyPassword($societyId, $currentPassword, $newPassword);
        if ($result['ok']) {
            Response::success($result['message'], ['society_id' => $societyId]);
            return;
        }

        Response::error($result['message'], null, $result['status']);
    }

    /**
     * PACS Dashboard Data
     * GET ?action=pacs-dashboard&pacs_id=123
     */
    public function getDashboard(?int $pacsId): void {
        $data = $this->pacsModel->getDashboard($pacsId);
        Response::success('PACS dashboard data retrieved', $data);
    }

    /**
     * Update Provider Verification Status from PACS
     * POST ?action=pacs-update-status
     */
    public function updateProviderStatus(array $inputData): void {
        $providerId = (int)($inputData['provider_id'] ?? 0);
        $status     = trim((string)($inputData['status'] ?? ''));
        $reason     = trim((string)($inputData['reason'] ?? ''));

        if (!$providerId || !$status) {
            Response::error('Provider ID and status are required', null, 400);
            return;
        }

        $validStatuses = ['pending_verification', 'under_review', 'verified', 'rejected'];
        if (!in_array($status, $validStatuses, true)) {
            Response::error('Invalid status. Allowed: ' . implode(', ', $validStatuses), null, 400);
            return;
        }

        $updated = $this->providerModel->updateStatus($providerId, $status, $reason !== '' ? $reason : null);
        if ($updated) {
            Response::success('Provider status updated successfully', [
                'provider_id' => $providerId,
                'status'      => $status
            ]);
            return;
        }

        Response::error('Failed to update status', null, 500);
    }
}
