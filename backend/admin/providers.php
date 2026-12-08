<?php
$activePage = 'providers';
$pageTitle = 'Service Provider Approvals';
$pageDesc = 'Review partner profiles, KYC documents, and manage 2-step verification';
require __DIR__ . '/includes/header.php';
?>
<style>
    #view-providers .stats-grid {
        gap: 14px;
        margin-bottom: 18px;
    }
    #view-providers .stat-card {
        padding: 16px 18px;
    }
    #view-providers .stat-value {
        font-size: 28px;
        margin-top: 6px;
    }
    #view-providers .card-header {
        padding: 16px 20px;
        gap: 12px;
    }
    #view-providers .toolbar-controls {
        width: 100%;
        justify-content: space-between;
        gap: 10px;
    }
    #view-providers .search-box {
        width: 265px;
        min-width: 220px;
    }
    #view-providers table.providers-table {
        width: 100%;
        table-layout: fixed;
    }
    #view-providers table.providers-table th,
    #view-providers table.providers-table td {
        padding: 12px 12px;
        vertical-align: top;
        overflow-wrap: break-word;
        word-break: break-word;
    }
    #view-providers .provider-info {
        min-width: 0;
        gap: 10px;
    }
    #view-providers .contact-mini {
        font-size: 12px;
        color: #475569;
        margin-top: 4px;
        line-height: 1.4;
    }
    #view-providers .skills-chips {
        max-width: 100%;
        min-width: 0;
        margin-top: 6px;
        gap: 4px;
    }
    #view-providers .chip {
        font-size: 10.5px;
        padding: 2px 7px;
        border-radius: 5px;
    }
    #view-providers .provider-docs-wrap {
        margin-top: 6px;
        gap: 4px;
    }
    #view-providers .doc-pill {
        white-space: normal;
        font-size: 10.5px;
        padding: 2px 7px;
        line-height: 1.3;
    }
    #view-providers .area-pacs-line {
        font-size: 11.5px;
        color: #C2410C;
        font-weight: 700;
        margin-top: 4px;
        line-height: 1.35;
    }
    #view-providers .bank-mini-pill {
        display: inline-block;
        font-size: 10.5px;
        color: #1D4ED8;
        background: #EFF6FF;
        border: 1px solid #DBEAFE;
        border-radius: 6px;
        padding: 3px 7px;
        margin-top: 5px;
        font-weight: 600;
        line-height: 1.35;
    }
    #view-providers .pipeline-cell {
        display: flex;
        flex-direction: column;
        align-items: flex-start;
        gap: 5px;
    }
    #view-providers .actions-stack {
        min-width: 0;
        width: 100%;
        gap: 6px;
    }
    #view-providers .actions-row {
        display: grid;
        grid-template-columns: repeat(2, minmax(0, 1fr));
        gap: 5px;
    }
    #view-providers .actions-row.single {
        grid-template-columns: 1fr;
    }
    #view-providers .actions-row .btn {
        width: 100%;
        padding: 6px 8px;
        font-size: 11.5px;
        white-space: nowrap;
        overflow: hidden;
        text-overflow: ellipsis;
    }
    @media (max-width: 1100px) {
        #view-providers table.providers-table {
            table-layout: auto;
            min-width: 860px;
        }
    }
</style>
            <!-- ================= VIEW 1: SERVICE PROVIDERS ================= -->
            <div id="view-providers">
                <!-- Stats Section: 2-Step Verification Pipeline -->
                <div class="stats-grid">
                    <div class="stat-card all">
                        <div class="stat-title">Total Registered Providers</div>
                        <div class="stat-value" id="count-all">0</div>
                    </div>
                    <div class="stat-card pending" style="border-left: 4px solid #F59E0B;">
                        <div class="stat-title">L1: Pending PACS Interview</div>
                        <div class="stat-value" id="count-pending" style="color: #D97706;">0</div>
                    </div>
                    <div class="stat-card review" style="border-left: 4px solid #8B5CF6;">
                        <div class="stat-title">L2: Ready for Admin Approval</div>
                        <div class="stat-value" id="count-review" style="color: #7C3AED;">0</div>
                    </div>
                    <div class="stat-card verified">
                        <div class="stat-title">Approved & Verified</div>
                        <div class="stat-value" id="count-verified" style="color: var(--success);">0</div>
                    </div>
                    <div class="stat-card rejected">
                        <div class="stat-title">Rejected Applications</div>
                        <div class="stat-value" id="count-rejected" style="color: var(--danger);">0</div>
                    </div>
                </div>

                <!-- Providers List Section -->
                <div class="content-card">
                    <div class="card-header">
                        <div class="card-title">
                            <h3>Partner Applications (2-Step Verification: PACS → Admin)</h3>
                            <p>Level 1 (PACS): समिति स्तर पर साक्षात्कार • Level 2 (Admin): मुख्य एडमिन स्तर पर सत्यापन</p>
                        </div>
                        <div class="toolbar-controls">
                            <input
                                type="search"
                                id="provider-search"
                                class="search-box"
                                placeholder="🔍 Search name, phone, city, PACS..."
                                oninput="handleSearchInput(this.value)"
                            />
                            <div class="filters">
                                <button type="button" class="filter-btn active" data-filter="all" onclick="setFilter('all', this)">All</button>
                                <button type="button" class="filter-btn" data-filter="pending_verification" onclick="setFilter('pending_verification', this)">L1: Pending PACS</button>
                                <button type="button" class="filter-btn" data-filter="under_review" onclick="setFilter('under_review', this)">L2: Ready for Admin</button>
                                <button type="button" class="filter-btn" data-filter="verified" onclick="setFilter('verified', this)">Verified</button>
                                <button type="button" class="filter-btn" data-filter="rejected" onclick="setFilter('rejected', this)">Rejected</button>
                            </div>
                        </div>
                    </div>

                    <div class="table-responsive">
                        <table class="providers-table">
                            <thead>
                                <tr>
                                    <th style="width: 32%;">Partner, Contact &amp; KYC</th>
                                    <th style="width: 28%;">Area, PACS &amp; Bank</th>
                                    <th style="width: 21%;">Verification Pipeline</th>
                                    <th style="width: 19%;">Actions</th>
                                </tr>
                            </thead>
                            <tbody id="providers-table-body">
                                <tr>
                                    <td colspan="4" class="empty-state">Loading partner applications...</td>
                                </tr>
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            <!-- Partner Profile & KYC Document Preview Modal -->
            <div id="provider-detail-modal" class="modal-overlay" onclick="if(event.target===this) closeProviderModal()">
                <div class="modal" style="max-width: 840px;">
                    <div class="modal-header">
                        <h3 id="modal-provider-heading">Partner Profile &amp; KYC Details</h3>
                        <button type="button" class="modal-close" onclick="closeProviderModal()">&times;</button>
                    </div>
                    <div id="modal-provider-body"></div>
                    <div class="modal-footer" id="modal-provider-footer">
                        <button type="button" class="btn-cancel" onclick="closeProviderModal()">Close</button>
                    </div>
                </div>
            </div>

<script>
        let allProviders = [];
        let currentFilter = 'all';
        let currentSearchQuery = '';
        let initialDeepLinkHandled = false;
        let activeModalProviderId = null;

        function applyUrlParamsBeforeRender() {
            if (initialDeepLinkHandled) return;
            const params = new URLSearchParams(window.location.search);
            const urlFilter = params.get('filter');
            const allowedFilters = ['all', 'pending_verification', 'under_review', 'verified', 'rejected'];
            if (urlFilter && allowedFilters.includes(urlFilter)) {
                currentFilter = urlFilter;
                document.querySelectorAll('.filter-btn').forEach(btn => {
                    btn.classList.toggle('active', btn.dataset.filter === urlFilter);
                });
            }
            const urlSearch = params.get('q');
            if (urlSearch) {
                currentSearchQuery = urlSearch.trim().toLowerCase();
                const searchInput = document.getElementById('provider-search');
                if (searchInput) searchInput.value = urlSearch;
            }
        }

        function openDeepLinkedProviderIfNeeded() {
            if (initialDeepLinkHandled) return;
            initialDeepLinkHandled = true;
            const params = new URLSearchParams(window.location.search);
            const pid = params.get('provider_id');
            if (pid) {
                openProviderModal(Number(pid));
            }
        }

        async function loadProviders() {
            try {
                const res = await fetch(`${API_URL}?action=admin-list-providers`);
                const result = await res.json();
                if (result.success) {
                    allProviders = Array.isArray(result?.data?.providers)
                        ? result.data.providers
                        : (Array.isArray(result?.data) ? result.data : []);
                    const sideCount = document.getElementById('side-count-providers');
                    if (sideCount) sideCount.innerText = allProviders.length;
                    applyUrlParamsBeforeRender();
                    updateStats();
                    renderTable();
                    openDeepLinkedProviderIfNeeded();
                    const modalEl = document.getElementById('provider-detail-modal');
                    if (activeModalProviderId && modalEl && modalEl.classList.contains('active')) {
                        openProviderModal(activeModalProviderId);
                    }
                } else {
                    showToast('Failed to load: ' + (result.message || 'Unknown error'), true);
                }
            } catch (err) {
                console.error(err);
                showToast('Network error loading providers.', true);
            }
        }

        function updateStats() {
            const counts = {
                all: allProviders.length,
                pending: allProviders.filter(p => !p.verification_status || p.verification_status === 'pending_verification' || p.verification_status === 'pending').length,
                review: allProviders.filter(p => p.verification_status === 'under_review').length,
                verified: allProviders.filter(p => p.verification_status === 'verified').length,
                rejected: allProviders.filter(p => p.verification_status === 'rejected').length
            };
            const elAll = document.getElementById('count-all'); if (elAll) elAll.innerText = counts.all;
            const elPending = document.getElementById('count-pending'); if (elPending) elPending.innerText = counts.pending;
            const elReview = document.getElementById('count-review'); if (elReview) elReview.innerText = counts.review;
            const elVer = document.getElementById('count-verified'); if (elVer) elVer.innerText = counts.verified;
            const elRej = document.getElementById('count-rejected'); if (elRej) elRej.innerText = counts.rejected;
        }

        function setFilter(filter, btn) {
            currentFilter = filter;
            document.querySelectorAll('.filter-btn').forEach(b => b.classList.remove('active'));
            if (btn) btn.classList.add('active');
            renderTable();
        }

        function handleSearchInput(val) {
            currentSearchQuery = (val || '').trim().toLowerCase();
            renderTable();
        }

        function parseProviderDocs(p) {
            if (Array.isArray(p.documents) && p.documents.length > 0) {
                return p.documents;
            }
            if (p.id_documents_json) {
                try {
                    const parsed = JSON.parse(p.id_documents_json);
                    if (Array.isArray(parsed)) return parsed;
                } catch (_) {}
            }
            return [];
        }

        function buildAvatarHtml(p, sizeClass = 'avatar-img', sizePx = 44) {
            const initial = p.name ? escapeHtml(p.name.trim().charAt(0).toUpperCase()) : 'P';
            const photoUrl = resolveBackendAssetUrl(p.profile_photo);
            if (!photoUrl) {
                return `<div class="avatar" style="width:${sizePx}px;height:${sizePx}px;">${initial}</div>`;
            }
            const rawEscaped = escapeHtml(p.profile_photo);
            return `<img src="${escapeHtml(photoUrl)}" alt="${escapeHtml(p.name || 'Provider')}" class="${sizeClass}" style="width:${sizePx}px;height:${sizePx}px;" onclick="openProviderModal(${p.id})" onerror="handleImageLoadError(this, '${rawEscaped}', '${initial}')" title="Click to preview profile photo" />`;
        }

        function getAttemptBadgeHtml(p, inline = false) {
            const attempt = Number(p.attempt_count || 1);
            const maxAttempts = Number(p.max_attempts || 3);
            const exhausted = attempt >= maxAttempts && p.verification_status === 'rejected';
            const bg = exhausted ? '#FEF2F2' : (attempt > 1 ? '#EFF6FF' : '#F1F5F9');
            const fg = exhausted ? '#B91C1C' : (attempt > 1 ? '#1D4ED8' : '#475569');
            const border = exhausted ? '#FECACA' : (attempt > 1 ? '#BFDBFE' : '#CBD5E1');
            const label = exhausted ? `Attempt ${attempt}/${maxAttempts} (Max)` : `Attempt ${attempt}/${maxAttempts}`;
            return `<span style="display:inline-block; font-size:10.5px; font-weight:700; padding:2px 8px; border-radius:999px; background:${bg}; color:${fg}; border:1px solid ${border};${inline ? ' margin-left:6px;' : ''}">${label}</span>`;
        }

        function shortDocLabel(rawType) {
            const t = String(rawType || 'KYC').toLowerCase();
            if (t.includes('aadhaar') || t.includes('aadhar') || t.includes('आधार')) return 'Aadhaar';
            if (t.includes('pan') || t.includes('पैन')) return 'PAN';
            if (t.includes('passbook') || t.includes('पासबुक')) return 'Passbook';
            if (t.includes('driving') || t.includes('लाइसेंस')) return 'DL';
            if (t.includes('voter') || t.includes('वोटर')) return 'Voter ID';
            return String(rawType || 'Doc').replace(/\([^)]*\)/g, '').trim() || 'Doc';
        }

        function maskShortVal(val, keepEnd = 4) {
            const s = String(val || '').trim();
            if (!s) return '';
            if (s.length <= keepEnd + 2) return s;
            return '••' + s.slice(-keepEnd);
        }

        function buildPipelineBadge(p, compact = true) {
            const status = p.verification_status || 'pending_verification';
            const attemptPill = getAttemptBadgeHtml(p, !compact);
            const activeReq = p.active_request || null;
            const step1 = activeReq && activeReq.step_1_pacs ? activeReq.step_1_pacs : null;
            const step2 = activeReq && activeReq.step_2_admin ? activeReq.step_2_admin : null;

            const step1Mini = step1
                ? `<div style="font-size:11px; color:#047857; font-weight:600; line-height:1.3;">✓ L1 (${escapeHtml(step1.actor_name || 'PACS')}): ${escapeHtml(step1.action === 'rejected' ? 'Rejected' : 'Verified')}</div>`
                : '';

            const wrapStart = compact ? '<div class="pipeline-cell">' : '<div>';
            const topRowStart = compact ? '' : '<div>';
            const topRowEnd = compact ? '' : '</div>';

            if (status === 'verified') {
                const l2Text = step2
                    ? `✓ L2 (${escapeHtml(step2.actor_name || 'Admin')})`
                    : '✓ Step 1 &amp; 2 Complete';
                return `
                    ${wrapStart}
                        ${topRowStart}<span class="badge verified">✅ Verified</span>${attemptPill}${topRowEnd}
                        ${step1Mini}
                        <div style="font-size:11px; color:#059669; font-weight:600;">${l2Text}</div>
                    </div>
                `;
            }
            if (status === 'under_review' && step1) {
                return `
                    ${wrapStart}
                        ${topRowStart}<span class="badge under_review">⏳ L2: Admin Review</span>${attemptPill}${topRowEnd}
                        <div style="font-size:11px; color:#6D28D9; font-weight:600; line-height:1.3;">✓ Step 1: ${escapeHtml((step1 && step1.actor_name) || 'समिति')} द्वारा सत्यापित</div>
                    </div>
                `;
            }
            if (status === 'rejected') {
                const reasonText = p.rejection_reason
                    ? (compact && p.rejection_reason.length > 44 ? p.rejection_reason.substring(0, 44) + '...' : p.rejection_reason)
                    : '';
                return `
                    ${wrapStart}
                        ${topRowStart}<span class="badge rejected">✕ Rejected</span>${attemptPill}${topRowEnd}
                        ${step1Mini}
                        ${reasonText ? `<div style="font-size:11px; color:#DC2626; line-height:1.3;" title="${escapeHtml(p.rejection_reason)}">${escapeHtml(reasonText)}</div>` : ''}
                    </div>
                `;
            }
            return `
                ${wrapStart}
                    ${topRowStart}<span class="badge pending_verification">⏳ L1: Pending PACS</span>${attemptPill}${topRowEnd}
                    <div style="font-size:11px; color:#B45309; font-weight:600; line-height:1.3;">समिति स्तर सत्यापन लंबित</div>
                </div>
            `;
        }

        function buildActionButtons(p) {
            const status = p.verification_status || 'pending_verification';
            const attempt = Number(p.attempt_count || 1);
            const maxAttempts = Number(p.max_attempts || 3);
            let statusActions = '';
            const hasStep1 = !!(p.active_request && p.active_request.step_1_pacs);

            if (status === 'under_review' && hasStep1) {
                statusActions = `
                    <button type="button" class="btn btn-approve" onclick="updateStatus(${p.id}, 'verified', 'Admin L2 Final Verification Approved')">✓ Approve</button>
                    <button type="button" class="btn btn-reject" onclick="updateStatus(${p.id}, 'rejected')">✕ Reject</button>
                `;
            } else if (status === 'pending_verification' || status === 'pending' || (status === 'under_review' && !hasStep1)) {
                statusActions = `
                    <button type="button" class="btn btn-approve" style="background:#0D9488;" onclick="confirmOverrideApprove(${p.id})" title="Level 1 PACS check pending — override directly">⚡ Override</button>
                    <button type="button" class="btn btn-reject" onclick="updateStatus(${p.id}, 'rejected')">✕ Reject</button>
                `;
            } else if (status === 'verified') {
                statusActions = `
                    <button type="button" class="btn btn-reject" style="grid-column: 1 / -1;" onclick="updateStatus(${p.id}, 'rejected')">Revoke Access</button>
                `;
            } else if (status === 'rejected') {
                const resetBtn = attempt < maxAttempts
                    ? `<button type="button" class="btn" style="background:#64748B; color:white;" onclick="updateStatus(${p.id}, 'pending_verification', 'Admin granted fresh verification attempt')" title="Open fresh Attempt #${attempt + 1}/${maxAttempts}">🔄 Reset L1</button>`
                    : `<span style="font-size:10px; color:#991B1B; font-weight:700; padding:4px 6px; background:#FEF2F2; border-radius:6px; border:1px solid #FECACA; text-align:center;">Max ${maxAttempts}/${maxAttempts}</span>`;
                statusActions = `
                    <button type="button" class="btn btn-approve" onclick="updateStatus(${p.id}, 'verified', 'Re-approved after review')">✓ Approve</button>
                    ${resetBtn}
                `;
            }

            return `
                <div class="actions-stack">
                    <div class="actions-row single">
                        <button type="button" class="btn btn-view" onclick="openProviderModal(${p.id})">👁️ Details &amp; KYC</button>
                    </div>
                    <div class="actions-row">
                        ${statusActions}
                    </div>
                </div>
            `;
        }

        function renderTable() {
            const tbody = document.getElementById('providers-table-body');
            if (!tbody) return;

            let filtered = allProviders;

            if (currentFilter !== 'all') {
                if (currentFilter === 'pending_verification') {
                    filtered = filtered.filter(p => !p.verification_status || p.verification_status === 'pending_verification' || p.verification_status === 'pending');
                } else {
                    filtered = filtered.filter(p => p.verification_status === currentFilter);
                }
            }

            if (currentSearchQuery) {
                filtered = filtered.filter(p => {
                    const docs = parseProviderDocs(p).map(d => `${d.document_type || ''} ${d.document_number || ''}`).join(' ');
                    const haystack = [
                        p.id, p.name, p.phone, p.email, p.category,
                        p.city, p.street_address, p.pincode,
                        p.district_name, p.tehseel_name, p.block_name, p.pacs_name,
                        p.bank_name, p.account_holder_name, p.account_number, p.ifsc_code, p.bank_branch, docs
                    ].filter(Boolean).join(' ').toLowerCase();
                    return haystack.includes(currentSearchQuery);
                });
            }

            if (filtered.length === 0) {
                tbody.innerHTML = `<tr><td colspan="4" class="empty-state">No service providers matched your filter.</td></tr>`;
                return;
            }

            tbody.innerHTML = filtered.map(p => {
                const avatarHtml = buildAvatarHtml(p, 'avatar-img', 42);
                const docs = parseProviderDocs(p);
                let docBadge = '';
                if (docs.length > 0) {
                    const docPills = docs.map(d => {
                        const docUrl = resolveBackendAssetUrl(d.file_path);
                        const docShort = escapeHtml(shortDocLabel(d.document_type));
                        const docNumFull = String(d.document_number || '');
                        const docNumShort = escapeHtml(maskShortVal(docNumFull, 4));
                        const docStatusIcon = d.verification_status === 'verified' ? '✅' : (d.verification_status === 'rejected' ? '❌' : '📄');
                        const viewLink = docUrl
                            ? `<a href="${escapeHtml(docUrl)}" target="_blank" rel="noopener" title="Open document">↗</a>`
                            : '';
                        return `
                            <span class="doc-pill" title="${escapeHtml(d.document_type || 'KYC')}: ${escapeHtml(docNumFull)}">
                                ${docStatusIcon} ${docShort}${docNumShort ? ': <strong>' + docNumShort + '</strong>' : ''} ${viewLink}
                            </span>
                        `;
                    }).join('');
                    docBadge = `<div class="provider-docs-wrap">${docPills}</div>`;
                }

                const skills = p.category
                    ? p.category.split(',').filter(s => s.trim()).map(s => `<span class="chip">${escapeHtml(s.trim())}</span>`).join('')
                    : '<span class="chip">General</span>';

                const formattedDate = p.created_at ? p.created_at.split(' ')[0] : '-';
                const fullAddress = escapeHtml(p.street_address ? `${p.street_address}, ${p.city || ''}` : (p.city || '-'));
                const pincodePart = p.pincode ? ` - <strong>${escapeHtml(p.pincode)}</strong>` : '';
                const bankShortAcc = maskShortVal(p.account_number, 4);

                return `
                    <tr>
                        <td>
                            <div class="provider-info">
                                ${avatarHtml}
                                <div style="min-width: 0; flex: 1;">
                                    <div class="provider-name">${escapeHtml(p.name || 'Unnamed Partner')}</div>
                                    <div class="provider-id">ID: #${p.id} • ${escapeHtml(formattedDate)}</div>
                                    <div class="contact-mini">
                                        <strong>📞 ${escapeHtml(p.phone || '-')}</strong>${p.email ? ` • ${escapeHtml(p.email)}` : ''}
                                    </div>
                                    <div class="skills-chips">${skills}</div>
                                    ${docBadge}
                                </div>
                            </div>
                        </td>
                        <td>
                            <div style="font-weight: 600; color: var(--dark); font-size: 12.5px; line-height: 1.35;">
                                ${fullAddress}${pincodePart}
                            </div>
                            ${(p.latitude != null && p.longitude != null) ? `<div style="font-size:11px; margin-top:3px;"><a href="https://maps.google.com/?q=${encodeURIComponent(p.latitude)},${encodeURIComponent(p.longitude)}" target="_blank" rel="noopener" style="color:#0284C7; font-weight:700; text-decoration:none;">📍 ${Number(p.latitude).toFixed(4)}, ${Number(p.longitude).toFixed(4)} ↗</a> • ${Number(p.service_radius || 15)} km</div>` : `<div style="font-size:11px; color:var(--gray-500); margin-top:3px;">Radius: ${Number(p.service_radius || 15)} km</div>`}
                            ${p.pacs_name ? `<div class="area-pacs-line">🏢 ${escapeHtml(p.pacs_name)}</div>` : ''}
                            ${p.district_name ? `<div style="font-size:11px; color:var(--gray-500); margin-top:2px;">${escapeHtml(p.district_name)}${p.block_name ? ` • ${escapeHtml(p.block_name)}` : ''}</div>` : ''}
                            ${p.bank_name ? `<div class="bank-mini-pill" title="A/C: ${escapeHtml(p.account_number || '-')} | IFSC: ${escapeHtml(p.ifsc_code || '-')}">🏦 ${escapeHtml(p.bank_name)}${bankShortAcc ? ' • ' + escapeHtml(bankShortAcc) : ''}</div>` : ''}
                        </td>
                        <td>${buildPipelineBadge(p, true)}</td>
                        <td>${buildActionButtons(p)}</td>
                    </tr>
                `;
            }).join('');
        }

        function buildStepAuditCard(stepTitle, logEntry, pendingFallback, skippedNote = '') {
            if (!logEntry) {
                const text = skippedNote || pendingFallback;
                return `
                    <div style="border:1px dashed #CBD5E1; border-radius:10px; padding:11px; background:#F8FAFC;">
                        <div style="font-size:11px; font-weight:800; color:#64748B; text-transform:uppercase;">${stepTitle}</div>
                        <div style="font-size:12.5px; color:#64748B; margin-top:5px;">⏳ ${escapeHtml(text)}</div>
                    </div>
                `;
            }
            const act = String(logEntry.action || '').toLowerCase();
            const isRej = act === 'rejected';
            const isOverride = act === 'overridden';
            const border = isRej ? '#FECACA' : (isOverride ? '#99F6E4' : '#BBF7D0');
            const bg = isRej ? '#FEF2F2' : (isOverride ? '#F0FDFA' : '#F0FDF4');
            const pillBg = isRej ? '#DC2626' : (isOverride ? '#0D9488' : '#16A34A');
            const actLabel = isRej ? 'REJECTED' : (isOverride ? 'OVERRIDDEN' : 'APPROVED');
            const actorLine = escapeHtml(logEntry.actor_name || logEntry.actor_role || 'Reviewer');
            const pacsExtra = logEntry.actor_pacs_name ? ` (${escapeHtml(logEntry.actor_pacs_name)})` : '';
            const remarksHtml = logEntry.remarks
                ? `<div style="font-size:12px; color:#334155; margin-top:6px; padding-top:6px; border-top:1px solid ${border};"><strong>Remarks:</strong> ${escapeHtml(logEntry.remarks)}</div>`
                : '';

            return `
                <div style="border:1px solid ${border}; border-radius:10px; padding:11px; background:${bg};">
                    <div style="display:flex; justify-content:space-between; align-items:center; gap:6px;">
                        <span style="font-size:11px; font-weight:800; color:#0F172A; text-transform:uppercase;">${stepTitle}</span>
                        <span style="font-size:10px; font-weight:800; color:#FFF; background:${pillBg}; padding:2px 7px; border-radius:999px;">${actLabel}</span>
                    </div>
                    <div style="font-size:12px; color:#0F172A; font-weight:700; margin-top:5px;">By: ${actorLine}${pacsExtra}</div>
                    <div style="font-size:11px; color:#475569; margin-top:2px;">🕒 ${escapeHtml(logEntry.created_at || '-')}</div>
                    ${remarksHtml}
                </div>
            `;
        }

        function formatLogActionLabel(log) {
            const step = Number(log.step_level || 0);
            const act = String(log.action || '');
            const map = {
                submitted: 'Submitted Application',
                reapplied: 'Partner Re-Applied',
                doc_verified: 'Document Verified',
                doc_rejected: 'Document Rejected',
                overridden: 'L2 Admin Override',
                approved: step === 1 ? 'L1 PACS Approved' : (step === 2 ? 'L2 Admin Approved' : 'Reset / Opened'),
                rejected: step === 1 ? 'L1 PACS Rejected' : 'L2 Admin Rejected'
            };
            return map[act] || act;
        }

        function buildAttemptTimelineHtml(p) {
            const requests = Array.isArray(p.verification_requests) ? [...p.verification_requests].reverse() : [];
            if (requests.length === 0) {
                return `<div style="font-size:12.5px; color:#64748B; padding:10px; border:1px dashed #CBD5E1; border-radius:8px;">No request timeline recorded yet.</div>`;
            }

            return requests.map(req => {
                const reqLogs = Array.isArray(req.logs) ? req.logs : [];
                const reqStatus = String(req.status || 'pending_verification');
                const isActive = Number(req.id) === Number(p.active_request_id);
                const statusBadge = `<span class="badge ${escapeHtml(reqStatus)}">${escapeHtml(reqStatus.replace(/_/g, ' ').toUpperCase())}</span>`;

                const logsHtml = reqLogs.length > 0
                    ? reqLogs.map(log => `
                        <div style="display:flex; justify-content:space-between; align-items:flex-start; gap:10px; padding:7px 0; border-top:1px solid #F1F5F9; font-size:12px;">
                            <div style="min-width:0; flex:1;">
                                <div style="font-weight:700; color:#0F172A;">
                                    ${escapeHtml(formatLogActionLabel(log))}
                                    <span style="font-weight:500; color:#64748B;">• by ${escapeHtml(log.actor_name || log.actor_role || 'System')} (${escapeHtml((log.actor_role || '').toUpperCase())})</span>
                                </div>
                                ${log.remarks ? `<div style="color:#475569; margin-top:2px;">💬 ${escapeHtml(log.remarks)}</div>` : ''}
                            </div>
                            <div style="font-size:11px; color:#64748B; white-space:nowrap;">${escapeHtml(log.created_at || '-')}</div>
                        </div>
                    `).join('')
                    : `<div style="font-size:12px; color:#94A3B8; padding-top:6px;">No granular events logged for this request.</div>`;

                return `
                    <div style="border:1px solid ${isActive ? '#93C5FD' : '#E2E8F0'}; border-radius:10px; padding:11px 13px; background:${isActive ? '#F8FAFF' : '#FFFFFF'}; margin-bottom:10px;">
                        <div style="display:flex; flex-wrap:wrap; justify-content:space-between; align-items:center; gap:8px; margin-bottom:6px;">
                            <div style="font-size:13px; font-weight:800; color:#0F172A;">
                                Attempt #${Number(req.attempt_no || 1)}
                                <span style="font-size:11px; font-weight:600; color:#64748B; margin-left:4px;">(${escapeHtml(req.request_code || ('VR-' + p.id + '-' + req.attempt_no))})</span>
                                ${isActive ? '<span style="font-size:10px; font-weight:800; color:#1D4ED8; background:#DBEAFE; padding:2px 6px; border-radius:6px; margin-left:6px;">CURRENT</span>' : ''}
                            </div>
                            <div style="display:flex; align-items:center; gap:8px;">
                                <span style="font-size:11px; color:#64748B;">Submitted: ${escapeHtml(req.submitted_at || '-')}</span>
                                ${statusBadge}
                            </div>
                        </div>
                        ${logsHtml}
                    </div>
                `;
            }).join('');
        }

        function openProviderModal(providerId) {
            const p = allProviders.find(item => Number(item.id) === Number(providerId));
            if (!p) return;
            activeModalProviderId = Number(p.id);

            const docs = parseProviderDocs(p);
            const photoUrl = resolveBackendAssetUrl(p.profile_photo);
            const initial = p.name ? escapeHtml(p.name.trim().charAt(0).toUpperCase()) : 'P';
            const largeAvatar = photoUrl
                ? `<img src="${escapeHtml(photoUrl)}" alt="${escapeHtml(p.name || 'Partner')}" class="avatar-img" style="width:76px;height:76px;" onerror="handleImageLoadError(this, '${escapeHtml(p.profile_photo)}', '${initial}')" />`
                : `<div class="avatar" style="width:76px;height:76px;font-size:26px;">${initial}</div>`;

            const skills = p.category
                ? p.category.split(',').filter(s => s.trim()).map(s => `<span class="chip">${escapeHtml(s.trim())}</span>`).join('')
                : '<span class="chip">General</span>';

            const reqAttemptById = {};
            if (Array.isArray(p.verification_requests)) {
                p.verification_requests.forEach(r => { reqAttemptById[Number(r.id)] = Number(r.attempt_no || 1); });
            }

            const docCardsHtml = docs.length > 0
                ? `<div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 12px; margin-top: 8px;">
                    ${docs.map(d => {
                        const docUrl = resolveBackendAssetUrl(d.file_path);
                        const isImage = docUrl && /\.(jpe?g|png|webp|gif)(\?|$)/i.test(docUrl);
                        const docStatus = String(d.verification_status || 'pending').toLowerCase();
                        const docBadgeBg = docStatus === 'verified' ? '#DCFCE7' : (docStatus === 'rejected' ? '#FEE2E2' : '#FEF3C7');
                        const docBadgeFg = docStatus === 'verified' ? '#166534' : (docStatus === 'rejected' ? '#991B1B' : '#92400E');
                        const docAttempt = d.request_id && reqAttemptById[Number(d.request_id)] ? ` • Attempt #${reqAttemptById[Number(d.request_id)]}` : '';
                        const reviewerNote = d.verified_by_name
                            ? `<div style="font-size:11px; color:#475569; margin-top:4px;">Reviewed by: <strong>${escapeHtml(d.verified_by_name)}</strong>${d.verified_at ? ' (' + escapeHtml(d.verified_at) + ')' : ''}</div>`
                            : '';
                        const rejReason = (docStatus === 'rejected' && d.rejection_reason)
                            ? `<div style="font-size:11px; color:#DC2626; margin-top:3px;">Reason: ${escapeHtml(d.rejection_reason)}</div>`
                            : '';
                        const verifyControls = d.id
                            ? `<div style="display:flex; gap:6px; margin-top:8px;">
                                    <button type="button" class="btn btn-approve" style="padding:4px 8px; font-size:11px;" onclick="verifyDocument(${p.id}, ${d.id}, 'verified')">✓ Verify Doc</button>
                                    <button type="button" class="btn btn-reject" style="padding:4px 8px; font-size:11px;" onclick="verifyDocument(${p.id}, ${d.id}, 'rejected')">✕ Reject Doc</button>
                               </div>`
                            : '';
                        return `
                            <div style="border:1px solid #E2E8F0; border-radius:10px; padding:12px; background:#F8FAFC;">
                                <div style="display:flex; justify-content:space-between; align-items:center; gap:6px;">
                                    <div style="font-size:12px; font-weight:700; color:#0F172A;">${escapeHtml(d.document_type || 'Document')}${escapeHtml(docAttempt)}</div>
                                    <span style="font-size:10px; font-weight:800; padding:2px 6px; border-radius:6px; background:${docBadgeBg}; color:${docBadgeFg}; text-transform:uppercase;">${escapeHtml(docStatus)}</span>
                                </div>
                                <div style="font-size:12px; color:#475569; margin:3px 0 8px;">No: <strong>${escapeHtml(d.document_number || '-')}</strong></div>
                                ${docUrl && isImage ? `<a href="${escapeHtml(docUrl)}" target="_blank" rel="noopener"><img src="${escapeHtml(docUrl)}" alt="${escapeHtml(d.document_type || 'KYC')}" style="width:100%; height:130px; object-fit:cover; border-radius:8px; border:1px solid #CBD5E1; background:#FFF;" onerror="this.style.display='none'" /></a>` : ''}
                                ${docUrl ? `<div style="margin-top:8px;"><a href="${escapeHtml(docUrl)}" target="_blank" rel="noopener" style="font-size:12px; color:#0284C7; font-weight:700; text-decoration:underline;">Open Full Document ↗</a></div>` : `<div style="font-size:11px; color:#94A3B8;">No file uploaded</div>`}
                                ${reviewerNote}
                                ${rejReason}
                                ${verifyControls}
                            </div>
                        `;
                    }).join('')}
                   </div>`
                : '<div style="font-size:13px; color:#64748B;">No KYC documents attached.</div>';

            const activeReq = p.active_request || null;
            const step1Log = activeReq ? activeReq.step_1_pacs : null;
            const step2Log = activeReq ? activeReq.step_2_admin : null;
            const skippedL1Note = (!step1Log && step2Log && step2Log.action === 'overridden') ? 'Skipped via Direct Admin Override' : '';
            const step1Html = buildStepAuditCard('Level 1: PACS Verification', step1Log, 'Pending PACS Committee Interview', skippedL1Note);
            const step2Html = buildStepAuditCard('Level 2: Super Admin Review', step2Log, 'Awaiting Level 2 Final Approval');
            const timelineHtml = buildAttemptTimelineHtml(p);
            const activeReqCode = activeReq && activeReq.request_code ? activeReq.request_code : `VR-${p.id}-${p.attempt_count || 1}`;

            document.getElementById('modal-provider-heading').innerText = `Partner Profile — #${p.id} (${activeReqCode})`;
            document.getElementById('modal-provider-body').innerHTML = `
                <div style="display:flex; align-items:center; gap:16px; padding:14px; background:#F8FAFC; border:1px solid #E2E8F0; border-radius:12px; margin-bottom:16px;">
                    ${largeAvatar}
                    <div style="flex:1; min-width:0;">
                        <div style="font-size:18px; font-weight:800; color:#0F172A;">${escapeHtml(p.name || 'Unnamed Partner')}</div>
                        <div style="font-size:12.5px; color:#64748B; margin:2px 0 8px;">ID: #${p.id} • Registered: ${escapeHtml(p.created_at || '-')}</div>
                        ${buildPipelineBadge(p, false)}
                    </div>
                </div>

                <div style="margin-bottom:16px;">
                    <div style="font-size:12px; font-weight:700; color:#334155; margin-bottom:6px;">2-Step Verification Audit (Current Attempt #${Number(p.attempt_count || 1)}/${Number(p.max_attempts || 3)})</div>
                    <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(240px, 1fr)); gap:10px;">
                        ${step1Html}
                        ${step2Html}
                    </div>
                </div>

                <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap:12px; margin-bottom:16px;">
                    <div style="border:1px solid #E2E8F0; border-radius:10px; padding:12px;">
                        <div style="font-size:11px; font-weight:700; color:#64748B; text-transform:uppercase; margin-bottom:6px;">Contact &amp; Location</div>
                        <div style="font-size:13px; margin-bottom:4px;"><strong>📞 Phone:</strong> ${escapeHtml(p.phone || '-')}</div>
                        <div style="font-size:13px; margin-bottom:4px;"><strong>✉️ Email:</strong> ${escapeHtml(p.email || '-')}</div>
                        ${p.street_address ? `<div style="font-size:13px; margin-bottom:4px;"><strong>🏠 Street/Landmark:</strong> ${escapeHtml(p.street_address)}</div>` : ''}
                        <div style="font-size:13px; margin-bottom:4px;"><strong>📍 City / Pincode:</strong> ${escapeHtml(p.city || '-')}${p.pincode ? ` (${escapeHtml(p.pincode)})` : ''}</div>
                        <div style="font-size:13px; margin-bottom:4px;"><strong>📡 Service Radius:</strong> ${Number(p.service_radius || 15)} km</div>
                        <div style="font-size:13px;"><strong>🗺️ GPS:</strong> ${(p.latitude != null && p.longitude != null) ? `<a href="https://maps.google.com/?q=${encodeURIComponent(p.latitude)},${encodeURIComponent(p.longitude)}" target="_blank" rel="noopener" style="color:#0284C7; font-weight:700; text-decoration:underline;">${Number(p.latitude).toFixed(5)}, ${Number(p.longitude).toFixed(5)} (Map ↗)</a>` : '<span style="color:#94A3B8;">Not pinned</span>'}</div>
                    </div>
                    <div style="border:1px solid #E2E8F0; border-radius:10px; padding:12px;">
                        <div style="font-size:11px; font-weight:700; color:#64748B; text-transform:uppercase; margin-bottom:6px;">PACS &amp; Bank Account</div>
                        <div style="font-size:13px; margin-bottom:4px;"><strong>🏢 PACS:</strong> ${escapeHtml(p.pacs_name || '-')}</div>
                        <div style="font-size:13px; margin-bottom:4px;"><strong>🗺️ District/Tehseel/Block:</strong> ${escapeHtml(p.district_name || '-')}${p.tehseel_name ? ' / ' + escapeHtml(p.tehseel_name) : ''}${p.block_name ? ' / ' + escapeHtml(p.block_name) : ''}</div>
                        <div style="font-size:13px; margin-bottom:4px;"><strong>🏦 Bank:</strong> ${escapeHtml(p.bank_name || '-')}${p.bank_branch ? ' (' + escapeHtml(p.bank_branch) + ')' : ''}</div>
                        <div style="font-size:13px; margin-bottom:4px;"><strong>👤 Holder:</strong> ${escapeHtml(p.account_holder_name || p.name || '-')}</div>
                        <div style="font-size:13px;"><strong>💳 A/C &amp; IFSC:</strong> ${p.account_number ? escapeHtml(p.account_number) + ' • ' + escapeHtml(p.ifsc_code || '-') : '-'}</div>
                    </div>
                </div>

                <div style="margin-bottom:16px;">
                    <div style="display:flex; flex-wrap:wrap; justify-content:space-between; align-items:center; gap:8px; margin-bottom:6px;">
                        <div style="font-size:12px; font-weight:700; color:#334155;">Service Categories &amp; Skills</div>
                        <div style="font-size:11.5px; color:#475569;">
                            <strong>Experience:</strong> ${Number(p.experience_years || 0)} yrs
                            • <strong>Declaration:</strong> ${p.declaration_accepted ? '<span style="color:#059669;font-weight:700;">✓ Accepted</span>' : '<span style="color:#64748B;">Legacy</span>'}
                        </div>
                    </div>
                    <div class="skills-chips" style="max-width:100%;">${skills}</div>
                </div>

                <div style="margin-bottom:16px;">
                    <div style="font-size:12px; font-weight:700; color:#334155;">Uploaded KYC Documents (${docs.length})</div>
                    ${docCardsHtml}
                </div>

                <div>
                    <div style="font-size:12px; font-weight:700; color:#334155; margin-bottom:8px;">Multi-Attempt Request History &amp; Audit Logs (${Array.isArray(p.verification_requests) ? p.verification_requests.length : 0})</div>
                    ${timelineHtml}
                </div>
            `;

            document.getElementById('provider-detail-modal').classList.add('active');
        }

        function closeProviderModal() {
            activeModalProviderId = null;
            const modal = document.getElementById('provider-detail-modal');
            if (modal) modal.classList.remove('active');
        }

        async function verifyDocument(providerId, documentId, docStatus) {
            let reason = '';
            if (docStatus === 'rejected') {
                const input = prompt('Please enter reason for document rejection:', 'Document unclear or mismatch');
                if (input === null) return;
                reason = input.trim() || 'Document rejected by Admin';
            }

            try {
                const res = await fetch(`${API_URL}?action=admin-verify-document`, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({
                        document_id: documentId,
                        status: docStatus,
                        reason: reason
                    })
                });
                const data = await res.json();
                if (data.success) {
                    showToast(`Document #${documentId} marked ${docStatus.toUpperCase()}`);
                    loadProviders();
                } else {
                    showToast('Failed: ' + (data.message || 'Error'), true);
                }
            } catch (err) {
                console.error(err);
                showToast('Error verifying document.', true);
            }
        }

        async function updateStatus(providerId, newStatus, defaultReason = '') {
            let reason = defaultReason;
            if (newStatus === 'rejected') {
                const input = prompt('Please enter rejection reason (आवश्यकतानुसार कारण दर्ज करें):', 'Documents incomplete or criteria not met');
                if (input === null) return;
                reason = input.trim() || 'Review failed';
            }

            try {
                const res = await fetch(`${API_URL}?action=admin-update-status`, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({
                        provider_id: providerId,
                        status: newStatus,
                        reason: reason
                    })
                });

                const data = await res.json();
                if (data.success) {
                    showToast(`Partner #${providerId} status updated: ${newStatus.toUpperCase()}`);
                    loadProviders();
                } else {
                    showToast('Failed: ' + (data.message || 'Error'), true);
                }
            } catch (err) {
                console.error(err);
                showToast('Error updating status.', true);
            }
        }

        function confirmOverrideApprove(providerId) {
            const p = allProviders.find(item => Number(item.id) === Number(providerId));
            const partnerName = p && p.name ? p.name : `Partner #${providerId}`;
            if (confirm(`Notice: Level 1 (PACS Interview) has not been completed for ${partnerName} (#${providerId}).\n\nDo you want to proceed with Direct Admin Approval (Override)?`)) {
                updateStatus(providerId, 'verified', 'Direct Admin Override Approval');
            }
        }

        loadProviders();
</script>
<?php require __DIR__ . '/includes/footer.php'; ?>
