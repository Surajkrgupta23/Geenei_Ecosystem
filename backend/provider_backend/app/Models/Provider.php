<?php
/**
 * Provider Data Model
 * Repository Pattern with MySQLi Prepared Statements
 * Normalized 3NF Schema:
 *   - providers (master snapshot)
 *   - provider_documents (per-request KYC documents)
 *   - provider_verification_requests (max 3 attempts per provider)
 *   - provider_verification_logs (append-only immutable multi-step audit log)
 */

declare(strict_types=1);

require_once __DIR__ . '/../../../config/database.php';

class Provider {
    private mysqli $db;
    private const DEFAULT_MAX_ATTEMPTS = 3;

    public function __construct() {
        $this->db = Database::getConnection();
    }

    public function getMaxVerificationAttempts(): int {
        try {
            $res = $this->db->query("SELECT setting_value FROM `app_settings` WHERE `setting_key` = 'max_verification_attempts' LIMIT 1");
            if ($res && $row = $res->fetch_assoc()) {
                $val = (int)$row['setting_value'];
                if ($val > 0) return $val;
            }
        } catch (Throwable $e) {}
        return self::DEFAULT_MAX_ATTEMPTS;
    }

    private function getBaseQuery(): string {
        return "SELECT 
            p.*,
            COALESCE(d.district_name, '') AS district_name,
            COALESCE(t.tehseel_name, '') AS tehseel_name,
            COALESCE(b.block_name, '') AS block_name,
            COALESCE(s.col4, '') AS pacs_name
        FROM providers p
        LEFT JOIN master_district d ON p.district_id = d.sno
        LEFT JOIN master_tehseel t ON p.tehseel_id = t.sno
        LEFT JOIN master_block b ON p.block_id = b.sno
        LEFT JOIN test2 s ON p.pacs_id = s.sno";
    }

    /**
     * Batch enrich providers with KYC documents, requests, step summaries, and audit logs.
     */
    private function hydrateProviders(array $rows): array {
        if (empty($rows)) return $rows;

        $ids = array_values(array_unique(array_map(fn($r) => (int)$r['id'], $rows)));
        $idList = implode(',', $ids);
        $maxAttempts = $this->getMaxVerificationAttempts();

        // 1. Batch load documents with reviewer display name resolved via 3NF JOIN
        $docsByProvider = [];
        try {
            $docSql = "
                SELECT doc.*,
                       COALESCE(
                           CASE doc.verified_by_role
                               WHEN 'admin' THEN COALESCE(NULLIF(TRIM(a.name), ''), CONCAT('@', a.username))
                               WHEN 'pacs' THEN COALESCE(NULLIF(TRIM(s.col31), ''), s.col4)
                               ELSE NULL
                           END,
                           ''
                       ) AS verified_by_name
                FROM provider_documents doc
                LEFT JOIN admins a ON doc.verified_by_role = 'admin' AND doc.verified_by_id = a.id
                LEFT JOIN test2 s ON doc.verified_by_role = 'pacs' AND doc.verified_by_id = s.sno
                WHERE doc.provider_id IN ({$idList})
                ORDER BY doc.id ASC
            ";
            $docRes = $this->db->query($docSql);
            if ($docRes) {
                while ($doc = $docRes->fetch_assoc()) {
                    $docsByProvider[(int)$doc['provider_id']][] = $doc;
                }
            }
        } catch (Throwable $e) {
            $docRes = $this->db->query("SELECT * FROM provider_documents WHERE provider_id IN ({$idList}) ORDER BY id ASC");
            if ($docRes) {
                while ($doc = $docRes->fetch_assoc()) {
                    $docsByProvider[(int)$doc['provider_id']][] = $doc;
                }
            }
        }

        // 2. Batch load verification requests (Attempts 1..3)
        $requestsByProvider = [];
        try {
            $reqRes = $this->db->query("
                SELECT *
                FROM provider_verification_requests
                WHERE provider_id IN ({$idList})
                ORDER BY attempt_no ASC, id ASC
            ");
            if ($reqRes) {
                while ($req = $reqRes->fetch_assoc()) {
                    $req['id'] = (int)$req['id'];
                    $req['provider_id'] = (int)$req['provider_id'];
                    $req['attempt_no'] = (int)$req['attempt_no'];
                    $req['current_step'] = (int)$req['current_step'];
                    $req['request_code'] = "VR-{$req['provider_id']}-{$req['attempt_no']}";
                    $req['step_1_pacs'] = null;
                    $req['step_2_admin'] = null;
                    $req['logs'] = [];
                    $requestsByProvider[$req['provider_id']][$req['id']] = $req;
                }
            }
        } catch (Throwable $e) {}

        // 3. Batch load immutable logs with dynamic 3NF actor name JOIN (zero stored actor names)
        $logsByProvider = [];
        try {
            $logSql = "
                SELECT l.*,
                       r.attempt_no,
                       COALESCE(
                           CASE l.actor_role
                               WHEN 'admin' THEN COALESCE(NULLIF(TRIM(a.name), ''), CONCAT('@', a.username))
                               WHEN 'pacs' THEN COALESCE(NULLIF(TRIM(s.col31), ''), s.col4)
                               WHEN 'provider' THEN pr.name
                               ELSE 'System'
                           END,
                           CASE l.actor_role
                               WHEN 'admin' THEN 'Admin'
                               WHEN 'pacs' THEN 'PACS Samiti'
                               WHEN 'provider' THEN 'Partner'
                               ELSE 'System'
                           END
                       ) AS actor_name,
                       CASE WHEN l.actor_role = 'pacs' THEN COALESCE(s.col4, '') ELSE '' END AS actor_pacs_name
                FROM provider_verification_logs l
                LEFT JOIN provider_verification_requests r ON r.id = l.request_id
                LEFT JOIN admins a ON l.actor_role = 'admin' AND l.actor_id = a.id
                LEFT JOIN test2 s ON l.actor_role = 'pacs' AND l.actor_id = s.sno
                LEFT JOIN providers pr ON l.actor_role = 'provider' AND l.actor_id = pr.id
                WHERE l.provider_id IN ({$idList})
                ORDER BY l.id ASC
            ";
            $logRes = $this->db->query($logSql);
            if ($logRes) {
                while ($log = $logRes->fetch_assoc()) {
                    $pid = (int)$log['provider_id'];
                    $rid = (int)$log['request_id'];
                    $stepLevel = (int)$log['step_level'];
                    $log['id'] = (int)$log['id'];
                    $log['request_id'] = $rid;
                    $log['provider_id'] = $pid;
                    $log['step_level'] = $stepLevel;
                    $log['attempt_no'] = isset($log['attempt_no']) ? (int)$log['attempt_no'] : 1;
                    $log['request_code'] = "VR-{$pid}-{$log['attempt_no']}";
                    if (!empty($log['metadata_json']) && is_string($log['metadata_json'])) {
                        $decodedMeta = json_decode($log['metadata_json'], true);
                        $log['metadata'] = is_array($decodedMeta) ? $decodedMeta : null;
                    } else {
                        $log['metadata'] = null;
                    }
                    unset($log['metadata_json']);

                    $logsByProvider[$pid][] = $log;

                    if (isset($requestsByProvider[$pid][$rid])) {
                        $requestsByProvider[$pid][$rid]['logs'][] = $log;
                        if ($stepLevel === 1 && in_array($log['action'], ['approved', 'rejected'], true)) {
                            $requestsByProvider[$pid][$rid]['step_1_pacs'] = $log;
                        } elseif ($stepLevel === 2 && in_array($log['action'], ['approved', 'rejected', 'overridden'], true)) {
                            $requestsByProvider[$pid][$rid]['step_2_admin'] = $log;
                        }
                    }
                }
            }
        } catch (Throwable $e) {}

        // 4. Attach hydrated fields to each provider row
        foreach ($rows as &$r) {
            $pid = (int)$r['id'];
            $r['documents'] = $docsByProvider[$pid] ?? [];
            if (!empty($r['documents'])) {
                $primary = $r['documents'][0];
                $r['id_type'] = $primary['document_type'] ?? '';
                $r['id_number'] = $primary['document_number'] ?? '';
                $r['id_document'] = $primary['file_path'] ?? '';
            } else {
                $r['id_type'] = $r['id_type'] ?? '';
                $r['id_number'] = $r['id_number'] ?? '';
                $r['id_document'] = $r['id_document'] ?? '';
            }

            $reqsMap = $requestsByProvider[$pid] ?? [];
            $reqsList = array_values($reqsMap);
            $attemptCount = !empty($reqsList)
                ? count($reqsList)
                : max(1, (int)($r['attempt_count'] ?? 1));
            if (isset($r['attempt_count']) && (int)$r['attempt_count'] > $attemptCount) {
                $attemptCount = (int)$r['attempt_count'];
            }

            $activeReqId = isset($r['active_request_id']) ? (int)$r['active_request_id'] : null;
            $activeReq = ($activeReqId && isset($reqsMap[$activeReqId]))
                ? $reqsMap[$activeReqId]
                : (!empty($reqsList) ? end($reqsList) : null);

            $verifStatus = (string)($r['verification_status'] ?? 'pending_verification');
            $remaining = max(0, $maxAttempts - $attemptCount);

            $r['street_address'] = $r['street_address'] ?? '';
            $r['pincode'] = $r['pincode'] ?? '';
            $r['latitude'] = ($r['latitude'] !== null && $r['latitude'] !== '') ? (float)$r['latitude'] : null;
            $r['longitude'] = ($r['longitude'] !== null && $r['longitude'] !== '') ? (float)$r['longitude'] : null;
            $r['service_radius'] = isset($r['service_radius']) ? (int)$r['service_radius'] : 15;
            $r['experience_years'] = isset($r['experience_years']) ? (int)$r['experience_years'] : 0;
            $r['declaration_accepted'] = !empty($r['declaration_accepted']);
            $r['active_request_id'] = $activeReq['id'] ?? $activeReqId;
            $r['attempt_count'] = $attemptCount;
            $r['max_attempts'] = $maxAttempts;
            $r['remaining_attempts'] = $remaining;
            $r['can_reapply'] = ($verifStatus === 'rejected' && $attemptCount < $maxAttempts);
            $r['active_request'] = $activeReq;
            $r['verification_requests'] = $reqsList;
            $r['verification_logs'] = $logsByProvider[$pid] ?? [];
        }

        return $rows;
    }

    public function findByPhone(string $phone): ?array {
        $base = $this->getBaseQuery();
        $stmt = $this->db->prepare("{$base} WHERE p.phone = ? LIMIT 1");
        $stmt->bind_param("s", $phone);
        $stmt->execute();
        $result = $stmt->get_result();
        $row = $result->fetch_assoc();
        $stmt->close();
        if (!$row) return null;
        return $this->hydrateProviders([$row])[0];
    }

    public function findByEmail(string $email): ?array {
        $base = $this->getBaseQuery();
        $stmt = $this->db->prepare("{$base} WHERE p.email = ? LIMIT 1");
        $stmt->bind_param("s", $email);
        $stmt->execute();
        $result = $stmt->get_result();
        $row = $result->fetch_assoc();
        $stmt->close();
        if (!$row) return null;
        return $this->hydrateProviders([$row])[0];
    }

    public function findById(int $id): ?array {
        $base = $this->getBaseQuery();
        $stmt = $this->db->prepare("{$base} WHERE p.id = ? LIMIT 1");
        $stmt->bind_param("i", $id);
        $stmt->execute();
        $result = $stmt->get_result();
        $row = $result->fetch_assoc();
        $stmt->close();
        if (!$row) return null;
        return $this->hydrateProviders([$row])[0];
    }

    public function findByToken(string $token): ?array {
        $base = $this->getBaseQuery();
        $stmt = $this->db->prepare("{$base} WHERE p.auth_token = ? LIMIT 1");
        $stmt->bind_param("s", $token);
        $stmt->execute();
        $result = $stmt->get_result();
        $row = $result->fetch_assoc();
        $stmt->close();
        if (!$row) return null;
        return $this->hydrateProviders([$row])[0];
    }

    /**
     * Create new master provider record (Normalized: all registration fields + foreign keys)
     */
    public function create(array $data): int {
        $sql = "INSERT INTO providers (
            name, phone, email, password, category, experience_years,
            city, street_address, pincode, latitude, longitude, service_radius,
            profile_photo, verification_status,
            auth_token, fcm_token, token_expires_at,
            district_id, tehseel_id, block_id, pacs_id,
            bank_name, account_holder_name, account_number, ifsc_code, bank_branch,
            declaration_accepted, declaration_accepted_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)";

        $stmt = $this->db->prepare($sql);

        $name             = $data['name'];
        $phone            = $data['phone'];
        $email            = $data['email'];
        $password         = $data['password'];
        $category         = $data['category'];
        $expYears         = (int)($data['experience_years'] ?? 0);
        $city             = $data['city'];
        $streetAddress    = (isset($data['street_address']) && trim((string)$data['street_address']) !== '') ? trim((string)$data['street_address']) : null;
        $pincode          = (isset($data['pincode']) && trim((string)$data['pincode']) !== '') ? trim((string)$data['pincode']) : null;
        $latitude         = (isset($data['latitude']) && $data['latitude'] !== '' && is_numeric($data['latitude'])) ? (float)$data['latitude'] : null;
        $longitude        = (isset($data['longitude']) && $data['longitude'] !== '' && is_numeric($data['longitude'])) ? (float)$data['longitude'] : null;
        $serviceRadius    = isset($data['service_radius']) && (int)$data['service_radius'] > 0 ? (int)$data['service_radius'] : 15;
        $profilePhoto     = $data['profile_photo'] ?? null;
        $status           = $data['verification_status'] ?? 'pending_verification';
        $authToken        = $data['auth_token'];
        $fcmToken         = $data['fcm_token'] ?? null;
        $expiresAt        = $data['token_expires_at'] ?? null;
        $districtId       = isset($data['district_id']) && $data['district_id'] !== '' ? (int)$data['district_id'] : null;
        $tehseelId        = isset($data['tehseel_id']) && $data['tehseel_id'] !== '' ? (int)$data['tehseel_id'] : null;
        $blockId          = isset($data['block_id']) && $data['block_id'] !== '' ? (int)$data['block_id'] : null;
        $pacsId           = isset($data['pacs_id']) && $data['pacs_id'] !== '' ? (int)$data['pacs_id'] : null;
        $bankName         = $data['bank_name'] ?? null;
        $accHolderName    = $data['account_holder_name'] ?? null;
        $accNumber        = $data['account_number'] ?? null;
        $ifscCode         = $data['ifsc_code'] ?? null;
        $bankBranch       = (isset($data['bank_branch']) && trim((string)$data['bank_branch']) !== '') ? trim((string)$data['bank_branch']) : null;
        $declAccepted     = !empty($data['declaration_accepted']) ? 1 : 0;
        $declAcceptedAt   = $declAccepted === 1 ? ($data['declaration_accepted_at'] ?? date('Y-m-d H:i:s')) : null;

        $stmt->bind_param(
            "sssssisssddisssssiiiisssssis",
            $name, $phone, $email, $password, $category, $expYears,
            $city, $streetAddress, $pincode, $latitude, $longitude, $serviceRadius,
            $profilePhoto, $status,
            $authToken, $fcmToken, $expiresAt,
            $districtId, $tehseelId, $blockId, $pacsId,
            $bankName, $accHolderName, $accNumber, $ifscCode, $bankBranch,
            $declAccepted, $declAcceptedAt
        );

        $stmt->execute();
        $newId = (int)$this->db->insert_id;
        $stmt->close();

        return $newId;
    }

    /**
     * Create initial Attempt #1 verification request & log entry right after provider registration.
     */
    public function createInitialVerificationRequest(int $providerId, ?string $remarks = null, array $metadata = []): int {
        $this->db->begin_transaction();
        try {
            $reqId = $this->insertRequestLocked($providerId, 1, 'pending_verification', 1, $remarks);
            $upd = $this->db->prepare("UPDATE providers SET active_request_id = ?, attempt_count = 1 WHERE id = ?");
            $upd->bind_param("ii", $reqId, $providerId);
            $upd->execute();
            $upd->close();

            $this->insertLogLocked(
                $reqId,
                $providerId,
                0,
                'submitted',
                null,
                'pending_verification',
                'provider',
                $providerId,
                $remarks ?? 'Initial partner registration submitted',
                array_merge(['attempt_no' => 1], $metadata)
            );

            $this->db->commit();
            return $reqId;
        } catch (Throwable $e) {
            $this->db->rollback();
            throw $e;
        }
    }

    /**
     * Insert a row in provider_verification_requests inside an active transaction.
     */
    private function insertRequestLocked(
        int $providerId,
        int $attemptNo,
        string $status,
        int $currentStep,
        ?string $finalRemarks = null,
        bool $isCompleted = false
    ): int {
        $completedExpr = $isCompleted ? "NOW()" : "NULL";
        $stmt = $this->db->prepare("
            INSERT INTO provider_verification_requests (provider_id, attempt_no, status, current_step, final_remarks, completed_at)
            VALUES (?, ?, ?, ?, ?, {$completedExpr})
        ");
        $stmt->bind_param("iisis", $providerId, $attemptNo, $status, $currentStep, $finalRemarks);
        $stmt->execute();
        $reqId = (int)$this->db->insert_id;
        $stmt->close();
        return $reqId;
    }

    /**
     * Append an immutable row in provider_verification_logs inside an active transaction.
     */
    private function insertLogLocked(
        int $requestId,
        int $providerId,
        int $stepLevel,
        string $action,
        ?string $fromStatus,
        string $toStatus,
        string $actorRole,
        ?int $actorId,
        ?string $remarks = null,
        ?array $metadata = null
    ): void {
        $metaJson = (!empty($metadata)) ? json_encode($metadata, JSON_UNESCAPED_UNICODE) : null;
        $stmt = $this->db->prepare("
            INSERT INTO provider_verification_logs
                (request_id, provider_id, step_level, action, from_status, to_status, actor_role, actor_id, remarks, metadata_json)
            VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        ");
        $stmt->bind_param(
            "iiissssiss",
            $requestId,
            $providerId,
            $stepLevel,
            $action,
            $fromStatus,
            $toStatus,
            $actorRole,
            $actorId,
            $remarks,
            $metaJson
        );
        $stmt->execute();
        $stmt->close();
    }

    /**
     * Ensure an active request row exists for legacy providers before applying a status decision.
     */
    private function ensureActiveRequestLocked(array $provRow): array {
        $providerId = (int)$provRow['id'];
        $activeReqId = (int)($provRow['active_request_id'] ?? 0);

        if ($activeReqId > 0) {
            $chk = $this->db->prepare("SELECT * FROM provider_verification_requests WHERE id = ? AND provider_id = ? LIMIT 1");
            $chk->bind_param("ii", $activeReqId, $providerId);
            $chk->execute();
            $res = $chk->get_result();
            $req = $res ? $res->fetch_assoc() : null;
            $chk->close();
            if ($req) return $req;
        }

        // Fallback: latest existing request or create Attempt #1
        $latest = $this->db->prepare("SELECT * FROM provider_verification_requests WHERE provider_id = ? ORDER BY attempt_no DESC LIMIT 1");
        $latest->bind_param("i", $providerId);
        $latest->execute();
        $res = $latest->get_result();
        $req = $res ? $res->fetch_assoc() : null;
        $latest->close();

        if ($req) {
            $upd = $this->db->prepare("UPDATE providers SET active_request_id = ?, attempt_count = ? WHERE id = ?");
            $rid = (int)$req['id'];
            $att = (int)$req['attempt_no'];
            $upd->bind_param("iii", $rid, $att, $providerId);
            $upd->execute();
            $upd->close();
            return $req;
        }

        $initStatus = (string)($provRow['verification_status'] ?? 'pending_verification');
        if (!in_array($initStatus, ['pending_verification', 'under_review', 'verified', 'rejected'], true)) {
            $initStatus = 'pending_verification';
        }
        $initStep = $initStatus === 'under_review' ? 2 : (in_array($initStatus, ['verified', 'rejected'], true) ? 0 : 1);
        $newReqId = $this->insertRequestLocked(
            $providerId,
            1,
            $initStatus,
            $initStep,
            $provRow['rejection_reason'] ?? null,
            in_array($initStatus, ['verified', 'rejected'], true)
        );
        $upd = $this->db->prepare("UPDATE providers SET active_request_id = ?, attempt_count = 1 WHERE id = ?");
        $upd->bind_param("ii", $newReqId, $providerId);
        $upd->execute();
        $upd->close();

        $this->insertLogLocked(
            $newReqId,
            $providerId,
            0,
            'submitted',
            null,
            $initStatus,
            'provider',
            $providerId,
            'Initialized verification request'
        );

        return [
            'id'           => $newReqId,
            'provider_id'  => $providerId,
            'attempt_no'   => 1,
            'status'       => $initStatus,
            'current_step' => $initStep,
        ];
    }

    public function updateFcmToken(int $id, string $fcmToken): bool {
        $stmt = $this->db->prepare("UPDATE providers SET fcm_token = ? WHERE id = ?");
        $stmt->bind_param("si", $fcmToken, $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }

    public function updateToken(int $id, string $token, ?string $expiresAt = null): bool {
        $stmt = $this->db->prepare("UPDATE providers SET auth_token = ?, token_expires_at = ? WHERE id = ?");
        $stmt->bind_param("ssi", $token, $expiresAt, $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }

    /**
     * Multi-step verification update (Zero-overwrite: appends immutable logs + updates request + syncs provider snapshot).
     * Backward-compatible 3-arg signature for pacs-backend callers while accepting explicit actor metadata from AdminController.
     */
    public function updateStatus(
        int $id,
        string $status,
        ?string $reason = null,
        string $actorRole = '',
        ?int $actorId = null,
        ?array $metadata = null
    ): bool {
        $maxAttempts = $this->getMaxVerificationAttempts();

        $this->db->begin_transaction();
        try {
            $lockStmt = $this->db->prepare("SELECT * FROM providers WHERE id = ? FOR UPDATE");
            $lockStmt->bind_param("i", $id);
            $lockStmt->execute();
            $res = $lockStmt->get_result();
            $prov = $res ? $res->fetch_assoc() : null;
            $lockStmt->close();

            if (!$prov) {
                $this->db->rollback();
                return false;
            }

            $fromStatus = (string)($prov['verification_status'] ?? 'pending_verification');
            $activeReq = $this->ensureActiveRequestLocked($prov);
            $requestId = (int)$activeReq['id'];
            $attemptNo = (int)($activeReq['attempt_no'] ?? ($prov['attempt_count'] ?? 1));

            // Infer PACS actor seamlessly when called from untouched pacs-backend (3 args)
            if ($actorRole === '') {
                $actorRole = 'pacs';
                $actorId = !empty($prov['pacs_id']) ? (int)$prov['pacs_id'] : null;
            }

            $cleanReason = ($reason !== null && trim($reason) !== '') ? trim($reason) : null;

            // Special case: Resetting a REJECTED application to pending_verification starts a NEW attempt_no (up to max 3)
            if ($status === 'pending_verification' && $fromStatus === 'rejected') {
                if ($attemptNo >= $maxAttempts) {
                    throw new RuntimeException("अधिकतम {$maxAttempts} अवसर पूरे हो चुके हैं — नया री-अप्लाई संभव नहीं है।");
                }

                $newAttemptNo = $attemptNo + 1;
                $newReqId = $this->insertRequestLocked($id, $newAttemptNo, 'pending_verification', 1, null, false);

                $updProv = $this->db->prepare("
                    UPDATE providers
                    SET verification_status = 'pending_verification',
                        rejection_reason = NULL,
                        active_request_id = ?,
                        attempt_count = ?
                    WHERE id = ?
                ");
                $updProv->bind_param("iii", $newReqId, $newAttemptNo, $id);
                $updProv->execute();
                $updProv->close();

                $meta = array_merge($metadata ?? [], ['attempt_no' => $newAttemptNo, 'previous_request_id' => $requestId]);
                $this->insertLogLocked(
                    $newReqId,
                    $id,
                    0,
                    'reapplied',
                    $fromStatus,
                    'pending_verification',
                    $actorRole,
                    $actorId,
                    $cleanReason ?? "Attempt #{$newAttemptNo} started by {$actorRole}",
                    $meta
                );

                $this->db->commit();
                return true;
            }

            // Determine step_level, action, and request progression without overwriting older logs
            $stepLevel = 0;
            $action = 'submitted';
            $reqCurrentStep = 1;
            $isCompleted = false;
            $meta = $metadata ?? [];
            $meta['attempt_no'] = $attemptNo;

            if ($status === 'under_review') {
                $stepLevel = 1;
                $action = 'approved';
                $reqCurrentStep = 2;
                $isCompleted = false;
                $cleanReason = $cleanReason ?? 'Level 1 (PACS) document check passed';
            } elseif ($status === 'verified') {
                $stepLevel = 2;
                $reqCurrentStep = 0;
                $isCompleted = true;
                if ($fromStatus === 'pending_verification' || $fromStatus === 'pending') {
                    $action = 'overridden';
                    $meta['l1_overridden'] = true;
                    $cleanReason = $cleanReason ?? 'Direct Admin Override Approval (L1 skipped)';
                } else {
                    $action = 'approved';
                    $cleanReason = $cleanReason ?? 'Level 2 (Admin) interview passed & approved';
                }
            } elseif ($status === 'rejected') {
                $stepLevel = ($actorRole === 'pacs') ? 1 : 2;
                $action = 'rejected';
                $reqCurrentStep = 0;
                $isCompleted = true;
                $cleanReason = $cleanReason ?? 'Rejected during verification review';
            } else {
                // Re-opening pending inside same non-rejected attempt
                $stepLevel = 0;
                $action = 'submitted';
                $reqCurrentStep = 1;
                $isCompleted = false;
            }

            $completedSql = $isCompleted ? "NOW()" : "NULL";
            $updReq = $this->db->prepare("
                UPDATE provider_verification_requests
                SET status = ?,
                    current_step = ?,
                    final_remarks = COALESCE(?, final_remarks),
                    completed_at = {$completedSql}
                WHERE id = ?
            ");
            $updReq->bind_param("sisi", $status, $reqCurrentStep, $cleanReason, $requestId);
            $updReq->execute();
            $updReq->close();

            // Provider master snapshot: keep rejection_reason only when rejected, clear when approved/under_review
            $snapshotReason = ($status === 'rejected') ? $cleanReason : null;
            $updProv = $this->db->prepare("
                UPDATE providers
                SET verification_status = ?,
                    rejection_reason = ?,
                    active_request_id = ?
                WHERE id = ?
            ");
            $updProv->bind_param("ssii", $status, $snapshotReason, $requestId, $id);
            $updProv->execute();
            $updProv->close();

            $this->insertLogLocked(
                $requestId,
                $id,
                $stepLevel,
                $action,
                $fromStatus,
                $status,
                $actorRole,
                $actorId,
                $cleanReason,
                $meta
            );

            $this->db->commit();
            return true;
        } catch (Throwable $e) {
            $this->db->rollback();
            throw $e;
        }
    }

    /**
     * Record a document-level verify/reject action against the active request_id cleanly in audit log.
     */
    public function logDocumentReview(
        int $providerId,
        int $documentId,
        string $docType,
        string $docStatus,
        string $actorRole,
        ?int $actorId,
        ?string $remarks = null
    ): void {
        $this->db->begin_transaction();
        try {
            $lockStmt = $this->db->prepare("SELECT * FROM providers WHERE id = ? FOR UPDATE");
            $lockStmt->bind_param("i", $providerId);
            $lockStmt->execute();
            $res = $lockStmt->get_result();
            $prov = $res ? $res->fetch_assoc() : null;
            $lockStmt->close();

            if (!$prov) {
                $this->db->rollback();
                return;
            }

            $activeReq = $this->ensureActiveRequestLocked($prov);
            $requestId = (int)$activeReq['id'];
            $action = ($docStatus === 'verified') ? 'doc_verified' : 'doc_rejected';
            $stepLevel = ($actorRole === 'pacs') ? 1 : 2;
            $toStatus = (string)($prov['verification_status'] ?? 'pending_verification');

            $this->insertLogLocked(
                $requestId,
                $providerId,
                $stepLevel,
                $action,
                $toStatus,
                $toStatus,
                $actorRole,
                $actorId,
                $remarks ?? "{$docType}: {$docStatus}",
                [
                    'document_id'   => $documentId,
                    'document_type' => $docType,
                    'doc_status'    => $docStatus,
                ]
            );

            $this->db->commit();
        } catch (Throwable $e) {
            $this->db->rollback();
            throw $e;
        }
    }

    /**
     * Partner Re-Apply after rejection (strictly enforces max 3 attempts and rejected-only gate).
     */
    public function reapplyVerification(
        int $providerId,
        ?string $remarks = null,
        ?string $newProfilePhoto = null,
        array $newDocuments = []
    ): array {
        $maxAttempts = $this->getMaxVerificationAttempts();

        $this->db->begin_transaction();
        try {
            $lockStmt = $this->db->prepare("SELECT * FROM providers WHERE id = ? FOR UPDATE");
            $lockStmt->bind_param("i", $providerId);
            $lockStmt->execute();
            $res = $lockStmt->get_result();
            $prov = $res ? $res->fetch_assoc() : null;
            $lockStmt->close();

            if (!$prov) {
                throw new RuntimeException('पार्टनर रिकॉर्ड नहीं मिला (Provider not found).');
            }

            $fromStatus = (string)($prov['verification_status'] ?? 'pending_verification');
            if ($fromStatus !== 'rejected') {
                throw new RuntimeException('पुनः आवेदन केवल अस्वीकृत (Rejected) स्थिति में ही किया जा सकता है।');
            }

            $activeReq = $this->ensureActiveRequestLocked($prov);
            $prevReqId = (int)$activeReq['id'];
            $attemptCount = max((int)($prov['attempt_count'] ?? 1), (int)($activeReq['attempt_no'] ?? 1));

            if ($attemptCount >= $maxAttempts) {
                throw new RuntimeException("आपने सभी {$maxAttempts} प्रयास (Attempts) उपयोग कर लिए हैं। कृपया सहायता केंद्र से संपर्क करें।");
            }

            $newAttemptNo = $attemptCount + 1;
            $cleanRemarks = ($remarks !== null && trim($remarks) !== '')
                ? trim($remarks)
                : "Partner re-applied (Attempt #{$newAttemptNo}/{$maxAttempts})";

            $newReqId = $this->insertRequestLocked($providerId, $newAttemptNo, 'pending_verification', 1, null, false);

            // Insert any newly uploaded/corrected documents under this new request_id (keep older attempt docs intact)
            $insertedDocIds = [];
            if (!empty($newDocuments)) {
                $docStmt = $this->db->prepare("
                    INSERT INTO provider_documents (provider_id, request_id, document_type, document_number, file_path, verification_status)
                    VALUES (?, ?, ?, ?, ?, 'pending')
                ");
                foreach ($newDocuments as $doc) {
                    $dType = (string)$doc['type'];
                    $dNum  = (string)$doc['number'];
                    $dFile = $doc['file'] ?? null;
                    $docStmt->bind_param("iisss", $providerId, $newReqId, $dType, $dNum, $dFile);
                    $docStmt->execute();
                    $insertedDocIds[] = (int)$this->db->insert_id;
                }
                $docStmt->close();
            }

            if ($newProfilePhoto !== null && $newProfilePhoto !== '') {
                $updProv = $this->db->prepare("
                    UPDATE providers
                    SET verification_status = 'pending_verification',
                        rejection_reason = NULL,
                        profile_photo = ?,
                        active_request_id = ?,
                        attempt_count = ?
                    WHERE id = ?
                ");
                $updProv->bind_param("siii", $newProfilePhoto, $newReqId, $newAttemptNo, $providerId);
            } else {
                $updProv = $this->db->prepare("
                    UPDATE providers
                    SET verification_status = 'pending_verification',
                        rejection_reason = NULL,
                        active_request_id = ?,
                        attempt_count = ?
                    WHERE id = ?
                ");
                $updProv->bind_param("iii", $newReqId, $newAttemptNo, $providerId);
            }
            $updProv->execute();
            $updProv->close();

            $this->insertLogLocked(
                $newReqId,
                $providerId,
                0,
                'reapplied',
                $fromStatus,
                'pending_verification',
                'provider',
                $providerId,
                $cleanRemarks,
                [
                    'attempt_no'          => $newAttemptNo,
                    'previous_request_id' => $prevReqId,
                    'photo_updated'       => ($newProfilePhoto !== null && $newProfilePhoto !== ''),
                    'new_document_ids'    => $insertedDocIds,
                ]
            );

            $this->db->commit();

            return [
                'request_id'         => $newReqId,
                'attempt_no'         => $newAttemptNo,
                'max_attempts'       => $maxAttempts,
                'remaining_attempts' => max(0, $maxAttempts - $newAttemptNo),
            ];
        } catch (Throwable $e) {
            $this->db->rollback();
            throw $e;
        }
    }

    public function updateProfilePhoto(int $id, string $photoPath): bool {
        $stmt = $this->db->prepare("UPDATE providers SET profile_photo = ? WHERE id = ?");
        $stmt->bind_param("si", $photoPath, $id);
        $success = $stmt->execute();
        $stmt->close();
        return $success;
    }

    public function getAll(?string $status = null): array {
        $base = $this->getBaseQuery();
        $validStatuses = ['pending_verification', 'under_review', 'verified', 'rejected'];
        if ($status && in_array($status, $validStatuses, true)) {
            $stmt = $this->db->prepare("{$base} WHERE p.verification_status = ? ORDER BY p.id DESC");
            $stmt->bind_param("s", $status);
            $stmt->execute();
            $result = $stmt->get_result();
            $rows = $result->fetch_all(MYSQLI_ASSOC);
            $stmt->close();
        } else {
            $result = $this->db->query("{$base} ORDER BY p.id DESC");
            $rows = $result ? $result->fetch_all(MYSQLI_ASSOC) : [];
        }

        return $this->hydrateProviders($rows);
    }
}
