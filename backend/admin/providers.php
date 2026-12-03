<?php
$activePage = 'providers';
$pageTitle = 'Service Provider Approvals';
$pageDesc = 'Review partner profiles, KYC documents, and manage 2-step verification';
require __DIR__ . '/includes/header.php';
?>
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
                        <table>
                            <thead>
                                <tr>
                                    <th style="min-width: 250px;">Provider &amp; KYC Docs</th>
                                    <th style="min-width: 170px;">Contact Details</th>
                                    <th style="min-width: 175px;">Category &amp; Skills</th>
                                    <th style="min-width: 245px;">Area, PACS &amp; Bank</th>
                                    <th style="min-width: 185px;">2-Step Pipeline</th>
                                    <th style="min-width: 185px;">Actions</th>
                                </tr>
                            </thead>
                            <tbody id="providers-table-body">
                                <tr>
                                    <td colspan="6" class="empty-state">Loading partner applications...</td>
                                </tr>
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            <!-- Partner Profile & KYC Document Preview Modal -->
            <div id="provider-detail-modal" class="modal-overlay" onclick="if(event.target===this) closeProviderModal()">
                <div class="modal" style="max-width: 720px;">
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

        function buildPipelineBadge(p, compact = true) {
            const status = p.verification_status || 'pending_verification';
            if (status === 'verified') {
                return `
                    <div>
                        <span class="badge verified">✅ Verified &amp; Active</span>
                        <div style="font-size:11px; color:#059669; font-weight:600; margin-top:4px;">✓ Step 1 &amp; 2 Complete</div>
                    </div>
                `;
            }
            if (status === 'under_review') {
                return `
                    <div>
                        <span class="badge under_review">⏳ L2: Admin Interview</span>
                        <div style="font-size:11px; color:#6D28D9; font-weight:600; margin-top:4px;">✓ Step 1: समिति दस्तावेज़ सत्यापित</div>
                    </div>
                `;
            }
            if (status === 'rejected') {
                const reasonText = p.rejection_reason
                    ? (compact && p.rejection_reason.length > 36 ? p.rejection_reason.substring(0, 36) + '...' : p.rejection_reason)
                    : '';
                return `
                    <div>
                        <span class="badge rejected">✕ Rejected</span>
                        ${reasonText ? `<div style="font-size:11px; color:#DC2626; margin-top:4px;" title="${escapeHtml(p.rejection_reason)}">${escapeHtml(reasonText)}</div>` : ''}
                    </div>
                `;
            }
            return `
                <div>
                    <span class="badge pending_verification">⏳ L1: Pending PACS</span>
                    <div style="font-size:11px; color:#B45309; font-weight:600; margin-top:4px;">दस्तावेज़ समिति स्तर पर सत्यापन लंबित</div>
                </div>
            `;
        }

        function buildActionButtons(p) {
            const status = p.verification_status || 'pending_verification';
            let statusActions = '';

            if (status === 'under_review') {
                statusActions = `
                    <button type="button" class="btn btn-approve" onclick="updateStatus(${p.id}, 'verified')">✓ Approve</button>
                    <button type="button" class="btn btn-reject" onclick="updateStatus(${p.id}, 'rejected')">✕ Reject</button>
                `;
            } else if (status === 'pending_verification' || status === 'pending') {
                statusActions = `
                    <button type="button" class="btn btn-approve" style="background:#0D9488;" onclick="confirmOverrideApprove(${p.id})" title="Level 1 PACS check pending — override directly">⚡ Override Approve</button>
                    <button type="button" class="btn btn-reject" onclick="updateStatus(${p.id}, 'rejected')">✕ Reject</button>
                `;
            } else if (status === 'verified') {
                statusActions = `
                    <button type="button" class="btn btn-reject" onclick="updateStatus(${p.id}, 'rejected')">Revoke Access</button>
                `;
            } else if (status === 'rejected') {
                statusActions = `
                    <button type="button" class="btn btn-approve" onclick="updateStatus(${p.id}, 'verified')">Re-Approve</button>
                    <button type="button" class="btn" style="background:#64748B; color:white;" onclick="updateStatus(${p.id}, 'pending_verification')">Reset L1</button>
                `;
            }

            return `
                <div class="actions-stack">
                    <div class="actions-row">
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
                        p.city, p.district_name, p.block_name, p.pacs_name,
                        p.bank_name, p.account_number, p.ifsc_code, docs
                    ].filter(Boolean).join(' ').toLowerCase();
                    return haystack.includes(currentSearchQuery);
                });
            }

            if (filtered.length === 0) {
                tbody.innerHTML = `<tr><td colspan="6" class="empty-state">No service providers matched your filter.</td></tr>`;
                return;
            }

            tbody.innerHTML = filtered.map(p => {
                const avatarHtml = buildAvatarHtml(p, 'avatar-img', 44);
                const docs = parseProviderDocs(p);
                let docBadge = '';
                if (docs.length > 0) {
                    const docPills = docs.map(d => {
                        const docUrl = resolveBackendAssetUrl(d.file_path);
                        const docTitle = escapeHtml(d.document_type || 'KYC Doc');
                        const docNum = escapeHtml(d.document_number || '');
                        const viewLink = docUrl
                            ? `<a href="${escapeHtml(docUrl)}" target="_blank" rel="noopener">View ↗</a>`
                            : '';
                        return `
                            <span class="doc-pill" title="${docTitle}${docNum ? ': ' + docNum : ''}">
                                📄 ${docTitle}${docNum ? ': <strong>' + docNum + '</strong>' : ''} ${viewLink}
                            </span>
                        `;
                    }).join('');
                    docBadge = `<div class="provider-docs-wrap">${docPills}</div>`;
                }

                const skills = p.category
                    ? p.category.split(',').filter(s => s.trim()).map(s => `<span class="chip">${escapeHtml(s.trim())}</span>`).join('')
                    : '<span class="chip">General</span>';

                const formattedDate = p.created_at ? p.created_at.split(' ')[0] : '-';

                return `
                    <tr>
                        <td>
                            <div class="provider-info">
                                ${avatarHtml}
                                <div style="min-width: 0; flex: 1;">
                                    <div class="provider-name">${escapeHtml(p.name || 'Unnamed Partner')}</div>
                                    <div class="provider-id">ID: #${p.id} • Joined ${escapeHtml(formattedDate)}</div>
                                    ${docBadge}
                                </div>
                            </div>
                        </td>
                        <td>
                            <div style="font-weight: 700; color: var(--dark);">${escapeHtml(p.phone || '-')}</div>
                            <div style="font-size: 12px; color: var(--gray-500); margin-top: 3px; word-break: break-word;">${escapeHtml(p.email || 'No email')}</div>
                        </td>
                        <td><div class="skills-chips">${skills}</div></td>
                        <td>
                            <div style="font-weight: 600; color: var(--dark); line-height: 1.35;">${escapeHtml(p.city || '-')}</div>
                            ${p.pacs_name ? `<div style="font-size:11.5px; color:#C2410C; font-weight:700; margin-top:4px;">🏢 ${escapeHtml(p.pacs_name)}</div>` : ''}
                            ${p.district_name ? `<div style="font-size:11px; color:var(--gray-500); margin-top:2px;">${escapeHtml(p.district_name)}${p.block_name ? ` • Block: ${escapeHtml(p.block_name)}` : ''}</div>` : ''}
                            ${p.bank_name ? `<div style="font-size:11px; color:#1D4ED8; background:#EFF6FF; border:1px solid #DBEAFE; border-radius:6px; padding:3px 7px; margin-top:5px; display:inline-block; font-weight:600;">🏦 ${escapeHtml(p.bank_name)} • A/C: ${escapeHtml(p.account_number || '-')} • IFSC: ${escapeHtml(p.ifsc_code || '-')}</div>` : ''}
                        </td>
                        <td>${buildPipelineBadge(p, true)}</td>
                        <td>${buildActionButtons(p)}</td>
                    </tr>
                `;
            }).join('');
        }

        function openProviderModal(providerId) {
            const p = allProviders.find(item => Number(item.id) === Number(providerId));
            if (!p) return;

            const docs = parseProviderDocs(p);
            const photoUrl = resolveBackendAssetUrl(p.profile_photo);
            const initial = p.name ? escapeHtml(p.name.trim().charAt(0).toUpperCase()) : 'P';
            const largeAvatar = photoUrl
                ? `<img src="${escapeHtml(photoUrl)}" alt="${escapeHtml(p.name || 'Partner')}" class="avatar-img" style="width:76px;height:76px;" onerror="handleImageLoadError(this, '${escapeHtml(p.profile_photo)}', '${initial}')" />`
                : `<div class="avatar" style="width:76px;height:76px;font-size:26px;">${initial}</div>`;

            const skills = p.category
                ? p.category.split(',').filter(s => s.trim()).map(s => `<span class="chip">${escapeHtml(s.trim())}</span>`).join('')
                : '<span class="chip">General</span>';

            const docCardsHtml = docs.length > 0
                ? `<div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap: 12px; margin-top: 8px;">
                    ${docs.map(d => {
                        const docUrl = resolveBackendAssetUrl(d.file_path);
                        const isImage = docUrl && /\.(jpe?g|png|webp|gif)(\?|$)/i.test(docUrl);
                        return `
                            <div style="border:1px solid #E2E8F0; border-radius:10px; padding:12px; background:#F8FAFC;">
                                <div style="font-size:12px; font-weight:700; color:#0F172A;">${escapeHtml(d.document_type || 'Document')}</div>
                                <div style="font-size:12px; color:#475569; margin:3px 0 8px;">No: <strong>${escapeHtml(d.document_number || '-')}</strong></div>
                                ${docUrl && isImage ? `<a href="${escapeHtml(docUrl)}" target="_blank" rel="noopener"><img src="${escapeHtml(docUrl)}" alt="${escapeHtml(d.document_type || 'KYC')}" style="width:100%; height:130px; object-fit:cover; border-radius:8px; border:1px solid #CBD5E1; background:#FFF;" onerror="this.style.display='none'" /></a>` : ''}
                                ${docUrl ? `<div style="margin-top:8px;"><a href="${escapeHtml(docUrl)}" target="_blank" rel="noopener" style="font-size:12px; color:#0284C7; font-weight:700; text-decoration:underline;">Open Full Document ↗</a></div>` : `<div style="font-size:11px; color:#94A3B8;">No file uploaded</div>`}
                            </div>
                        `;
                    }).join('')}
                   </div>`
                : '<div style="font-size:13px; color:#64748B;">No KYC documents attached.</div>';

            document.getElementById('modal-provider-heading').innerText = `Partner Profile — #${p.id}`;
            document.getElementById('modal-provider-body').innerHTML = `
                <div style="display:flex; align-items:center; gap:16px; padding:14px; background:#F8FAFC; border:1px solid #E2E8F0; border-radius:12px; margin-bottom:16px;">
                    ${largeAvatar}
                    <div style="flex:1; min-width:0;">
                        <div style="font-size:18px; font-weight:800; color:#0F172A;">${escapeHtml(p.name || 'Unnamed Partner')}</div>
                        <div style="font-size:12.5px; color:#64748B; margin:2px 0 8px;">ID: #${p.id} • Registered: ${escapeHtml(p.created_at || '-')}</div>
                        ${buildPipelineBadge(p, false)}
                    </div>
                </div>

                <div style="display:grid; grid-template-columns: repeat(auto-fit, minmax(220px, 1fr)); gap:12px; margin-bottom:16px;">
                    <div style="border:1px solid #E2E8F0; border-radius:10px; padding:12px;">
                        <div style="font-size:11px; font-weight:700; color:#64748B; text-transform:uppercase; margin-bottom:6px;">Contact &amp; Location</div>
                        <div style="font-size:13px; margin-bottom:4px;"><strong>📞 Phone:</strong> ${escapeHtml(p.phone || '-')}</div>
                        <div style="font-size:13px; margin-bottom:4px;"><strong>✉️ Email:</strong> ${escapeHtml(p.email || '-')}</div>
                        <div style="font-size:13px;"><strong>📍 Address:</strong> ${escapeHtml(p.city || '-')}</div>
                    </div>
                    <div style="border:1px solid #E2E8F0; border-radius:10px; padding:12px;">
                        <div style="font-size:11px; font-weight:700; color:#64748B; text-transform:uppercase; margin-bottom:6px;">PACS &amp; Bank Account</div>
                        <div style="font-size:13px; margin-bottom:4px;"><strong>🏢 PACS:</strong> ${escapeHtml(p.pacs_name || '-')}</div>
                        <div style="font-size:13px; margin-bottom:4px;"><strong>🗺️ District/Block:</strong> ${escapeHtml(p.district_name || '-')}${p.block_name ? ' / ' + escapeHtml(p.block_name) : ''}</div>
                        <div style="font-size:13px;"><strong>🏦 Bank:</strong> ${escapeHtml(p.bank_name || '-')}${p.account_number ? ' (A/C: ' + escapeHtml(p.account_number) + ', IFSC: ' + escapeHtml(p.ifsc_code || '-') + ')' : ''}</div>
                    </div>
                </div>

                <div style="margin-bottom:16px;">
                    <div style="font-size:12px; font-weight:700; color:#334155; margin-bottom:6px;">Service Categories &amp; Skills</div>
                    <div class="skills-chips" style="max-width:100%;">${skills}</div>
                </div>

                <div>
                    <div style="font-size:12px; font-weight:700; color:#334155;">Uploaded KYC Documents (${docs.length})</div>
                    ${docCardsHtml}
                </div>
            `;

            document.getElementById('provider-detail-modal').classList.add('active');
        }

        function closeProviderModal() {
            const modal = document.getElementById('provider-detail-modal');
            if (modal) modal.classList.remove('active');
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
