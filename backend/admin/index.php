<?php
$activePage = 'dashboard';
$pageTitle = 'Admin Analytics Dashboard';
$pageDesc = 'Live partner pipeline metrics, category distribution, and platform overview';
require __DIR__ . '/includes/header.php';
?>

<style>
    /* Clickable Top KPI Cards */
    a.kpi-card {
        background: var(--white);
        border: 1px solid var(--gray-200);
        border-radius: 15px;
        padding: 18px 20px;
        text-decoration: none;
        color: inherit;
        display: flex;
        flex-direction: column;
        justify-content: space-between;
        gap: 10px;
        box-shadow: 0 2px 8px rgba(15, 23, 42, 0.03);
        transition: transform 0.18s ease, box-shadow 0.18s ease, border-color 0.18s ease;
        position: relative;
        overflow: hidden;
    }
    a.kpi-card:hover {
        transform: translateY(-3px);
        box-shadow: 0 10px 24px rgba(15, 23, 42, 0.08);
        border-color: #CBD5E1;
    }
    .kpi-top {
        display: flex;
        justify-content: space-between;
        align-items: center;
        gap: 8px;
    }
    .kpi-label {
        font-size: 11.5px;
        font-weight: 700;
        color: var(--gray-500);
        text-transform: uppercase;
        letter-spacing: 0.45px;
    }
    .kpi-pill {
        font-size: 11px;
        font-weight: 700;
        padding: 3px 8px;
        border-radius: 999px;
        background: #F1F5F9;
        color: #475569;
        white-space: nowrap;
    }
    .kpi-val {
        font-size: 30px;
        font-weight: 800;
        color: var(--dark);
        line-height: 1.1;
    }
    .kpi-sub {
        font-size: 12px;
        color: var(--gray-500);
        display: flex;
        align-items: center;
        justify-content: space-between;
    }
    a.kpi-card:hover .kpi-arrow {
        color: var(--primary);
        transform: translateX(2px);
    }
    .kpi-arrow {
        font-weight: 700;
        transition: transform 0.18s ease, color 0.18s ease;
    }

    /* Analytics Grid */
    .analytics-grid {
        display: grid;
        grid-template-columns: repeat(2, minmax(0, 1fr));
        gap: 20px;
        margin-bottom: 20px;
    }
    @media (max-width: 1050px) {
        .analytics-grid {
            grid-template-columns: 1fr;
        }
    }
    .analytics-card {
        background: var(--white);
        border: 1px solid var(--gray-200);
        border-radius: 16px;
        padding: 20px 22px;
        box-shadow: 0 4px 12px rgba(15, 23, 42, 0.03);
        display: flex;
        flex-direction: column;
        justify-content: space-between;
        min-width: 0;
    }
    .analytics-head {
        display: flex;
        justify-content: space-between;
        align-items: flex-start;
        gap: 12px;
        margin-bottom: 16px;
    }
    .analytics-head h3 {
        font-size: 15.5px;
        font-weight: 800;
        color: var(--dark);
        margin: 0;
    }
    .analytics-head p {
        font-size: 12px;
        color: var(--gray-500);
        margin-top: 2px;
    }
    .analytics-link {
        text-decoration: none;
        font-size: 12px;
        font-weight: 700;
        color: var(--primary);
        background: #FFF7ED;
        border: 1px solid #FFEDD5;
        padding: 5px 10px;
        border-radius: 8px;
        white-space: nowrap;
        transition: all 0.15s;
    }
    .analytics-link:hover {
        background: var(--primary);
        color: #FFFFFF;
        border-color: var(--primary);
    }

    /* Donut Layout */
    .donut-wrap {
        display: flex;
        align-items: center;
        gap: 24px;
        flex-wrap: wrap;
    }
    .donut-box {
        position: relative;
        width: 164px;
        height: 164px;
        flex-shrink: 0;
        margin: 0 auto;
    }
    .donut-center {
        position: absolute;
        inset: 0;
        display: flex;
        flex-direction: column;
        align-items: center;
        justify-content: center;
        text-align: center;
        pointer-events: none;
    }
    .donut-center-val {
        font-size: 24px;
        font-weight: 800;
        color: var(--dark);
        line-height: 1;
    }
    .donut-center-lbl {
        font-size: 11px;
        font-weight: 600;
        color: var(--gray-500);
        margin-top: 4px;
    }
    .funnel-list {
        flex: 1;
        min-width: 210px;
        display: flex;
        flex-direction: column;
        gap: 11px;
    }
    .funnel-row {
        display: block;
        text-decoration: none;
        color: inherit;
        padding: 4px 6px;
        border-radius: 8px;
        transition: background 0.15s;
    }
    .funnel-row:hover {
        background: #F8FAFC;
    }
    .funnel-meta {
        display: flex;
        justify-content: space-between;
        align-items: center;
        font-size: 12.5px;
        font-weight: 600;
        margin-bottom: 5px;
    }
    .funnel-label {
        display: flex;
        align-items: center;
        gap: 7px;
        color: #1E293B;
    }
    .funnel-dot {
        width: 9px;
        height: 9px;
        border-radius: 50%;
        flex-shrink: 0;
    }
    .funnel-track {
        height: 7px;
        background: #F1F5F9;
        border-radius: 999px;
        overflow: hidden;
    }
    .funnel-fill {
        height: 100%;
        border-radius: 999px;
        transition: width 0.5s ease;
    }

    /* Readiness Metrics Footer */
    .readiness-strip {
        display: grid;
        grid-template-columns: repeat(3, 1fr);
        gap: 10px;
        margin-top: 16px;
        padding-top: 14px;
        border-top: 1px dashed var(--gray-200);
    }
    .readiness-item {
        background: #F8FAFC;
        border: 1px solid #E2E8F0;
        border-radius: 10px;
        padding: 9px 11px;
    }
    .readiness-item span {
        display: block;
        font-size: 11px;
        color: #64748B;
        font-weight: 600;
    }
    .readiness-item strong {
        display: block;
        font-size: 15px;
        color: #0F172A;
        font-weight: 800;
        margin-top: 2px;
    }

    /* Horizontal Bar Chart */
    .bar-chart-list {
        display: flex;
        flex-direction: column;
        gap: 11px;
    }
    .bar-row {
        display: block;
        text-decoration: none;
        color: inherit;
        padding: 4px 6px;
        border-radius: 8px;
        transition: background 0.15s;
    }
    .bar-row:hover {
        background: #FFF7ED;
    }
    .bar-top {
        display: flex;
        justify-content: space-between;
        font-size: 12.5px;
        font-weight: 600;
        color: #1E293B;
        margin-bottom: 5px;
        gap: 8px;
    }
    .bar-track {
        height: 9px;
        background: #F1F5F9;
        border-radius: 999px;
        overflow: hidden;
    }
    .bar-fill {
        height: 100%;
        border-radius: 999px;
        background: linear-gradient(90deg, #FF7A00 0%, #F59E0B 100%);
        transition: width 0.5s ease;
    }

    /* Timeline Column Chart */
    .timeline-bars {
        display: flex;
        align-items: flex-end;
        gap: 10px;
        height: 170px;
        padding: 18px 8px 4px;
        border-bottom: 1px solid var(--gray-200);
    }
    .t-col {
        flex: 1;
        min-width: 34px;
        display: flex;
        flex-direction: column;
        align-items: center;
        justify-content: flex-end;
        height: 100%;
        gap: 6px;
    }
    .t-count {
        font-size: 11.5px;
        font-weight: 800;
        color: #0F172A;
    }
    .t-bar {
        width: 100%;
        max-width: 40px;
        border-radius: 8px 8px 3px 3px;
        background: linear-gradient(180deg, #FF5E00 0%, #FB923C 100%);
        min-height: 8px;
        transition: height 0.45s ease;
        box-shadow: 0 3px 10px rgba(255, 94, 0, 0.2);
    }
    .t-labels {
        display: flex;
        gap: 10px;
        padding: 8px 8px 0;
    }
    .t-label {
        flex: 1;
        min-width: 34px;
        text-align: center;
        font-size: 11px;
        font-weight: 600;
        color: var(--gray-500);
    }

    /* Quick Section Strip */
    .quick-modules-grid {
        display: grid;
        grid-template-columns: repeat(auto-fit, minmax(220px, 1fr));
        gap: 16px;
    }
    a.module-tile {
        background: var(--white);
        border: 1px solid var(--gray-200);
        border-radius: 14px;
        padding: 16px 18px;
        text-decoration: none;
        color: inherit;
        display: flex;
        align-items: center;
        justify-content: space-between;
        gap: 12px;
        box-shadow: 0 2px 6px rgba(15, 23, 42, 0.02);
        transition: transform 0.18s ease, box-shadow 0.18s ease, border-color 0.18s ease;
    }
    a.module-tile:hover {
        transform: translateY(-2px);
        box-shadow: 0 8px 20px rgba(15, 23, 42, 0.07);
        border-color: #CBD5E1;
    }
    .module-left {
        display: flex;
        align-items: center;
        gap: 12px;
        min-width: 0;
    }
    .module-icon {
        width: 40px;
        height: 40px;
        border-radius: 11px;
        display: flex;
        align-items: center;
        justify-content: center;
        font-size: 19px;
        flex-shrink: 0;
    }
    .module-badge {
        font-size: 12px;
        font-weight: 800;
        padding: 4px 10px;
        border-radius: 999px;
        background: #F1F5F9;
        color: #0F172A;
        white-space: nowrap;
        flex-shrink: 0;
    }
</style>

<!-- ================= ROW 1: CLICKABLE KPI COUNTS ================= -->
<div class="stats-grid" style="grid-template-columns: repeat(auto-fit, minmax(185px, 1fr));">
    <a href="providers.php?filter=all" class="kpi-card" style="border-left: 4px solid var(--primary);">
        <div class="kpi-top">
            <span class="kpi-label">Total Providers</span>
            <span class="kpi-pill" id="kpi-total-pill">100%</span>
        </div>
        <div class="kpi-val" id="dash-total">-</div>
        <div class="kpi-sub">
            <span>Registered partners</span>
            <span class="kpi-arrow">Open →</span>
        </div>
    </a>

    <a href="providers.php?filter=pending_verification" class="kpi-card" style="border-left: 4px solid #F59E0B;">
        <div class="kpi-top">
            <span class="kpi-label">L1: Pending PACS</span>
            <span class="kpi-pill" id="kpi-l1-pill" style="background:#FEF3C7; color:#92400E;">0%</span>
        </div>
        <div class="kpi-val" id="dash-l1" style="color: #D97706;">-</div>
        <div class="kpi-sub">
            <span>Samiti interview queue</span>
            <span class="kpi-arrow">Filter →</span>
        </div>
    </a>

    <a href="providers.php?filter=under_review" class="kpi-card" style="border-left: 4px solid #8B5CF6;">
        <div class="kpi-top">
            <span class="kpi-label">L2: Ready for Admin</span>
            <span class="kpi-pill" id="kpi-l2-pill" style="background:#EDE9FE; color:#5B21B6;">0%</span>
        </div>
        <div class="kpi-val" id="dash-l2" style="color: #7C3AED;">-</div>
        <div class="kpi-sub">
            <span>Awaiting final approval</span>
            <span class="kpi-arrow">Review →</span>
        </div>
    </a>

    <a href="providers.php?filter=verified" class="kpi-card" style="border-left: 4px solid var(--success);">
        <div class="kpi-top">
            <span class="kpi-label">Verified Partners</span>
            <span class="kpi-pill" id="kpi-ver-pill" style="background:#D1FAE5; color:#065F46;">0%</span>
        </div>
        <div class="kpi-val" id="dash-verified" style="color: var(--success);">-</div>
        <div class="kpi-sub">
            <span>Approved &amp; active</span>
            <span class="kpi-arrow">View →</span>
        </div>
    </a>

    <a href="providers.php?filter=rejected" class="kpi-card" style="border-left: 4px solid var(--danger);">
        <div class="kpi-top">
            <span class="kpi-label">Rejected</span>
            <span class="kpi-pill" id="kpi-rej-pill" style="background:#FEE2E2; color:#991B1B;">0%</span>
        </div>
        <div class="kpi-val" id="dash-rejected" style="color: var(--danger);">-</div>
        <div class="kpi-sub">
            <span>Rejected / revoked</span>
            <span class="kpi-arrow">View →</span>
        </div>
    </a>
</div>

<!-- ================= ROW 2: PRIMARY ANALYTICS CHARTS ================= -->
<div class="analytics-grid">
    <!-- Left: Verification Pipeline Donut + KYC Readiness -->
    <div class="analytics-card">
        <div>
            <div class="analytics-head">
                <div>
                    <h3>Verification Pipeline &amp; Onboarding Health</h3>
                    <p>Click any stage below to jump directly to those partners</p>
                </div>
                <a href="providers.php" class="analytics-link">All Partners →</a>
            </div>

            <div class="donut-wrap">
                <div class="donut-box">
                    <svg viewBox="0 0 120 120" width="164" height="164" id="pipeline-donut-svg">
                        <circle cx="60" cy="60" r="46" fill="none" stroke="#F1F5F9" stroke-width="14"></circle>
                    </svg>
                    <div class="donut-center">
                        <div class="donut-center-val" id="donut-approval-rate">0%</div>
                        <div class="donut-center-lbl">Verified Rate</div>
                    </div>
                </div>

                <div class="funnel-list" id="pipeline-funnel-bars">
                    <div style="font-size:13px; color:var(--gray-500);">Loading pipeline analytics...</div>
                </div>
            </div>
        </div>

        <div class="readiness-strip">
            <div class="readiness-item">
                <span>KYC Docs Uploaded</span>
                <strong id="metric-kyc-rate">-</strong>
            </div>
            <div class="readiness-item">
                <span>Bank Details Linked</span>
                <strong id="metric-bank-rate">-</strong>
            </div>
            <div class="readiness-item">
                <span>Active PACS Linked</span>
                <strong id="metric-pacs-count">-</strong>
            </div>
        </div>
    </div>

    <!-- Right: Service Category Supply Analytics -->
    <div class="analytics-card">
        <div>
            <div class="analytics-head">
                <div>
                    <h3>Partners by Service Category</h3>
                    <p>Skill supply across master categories (click bar to filter)</p>
                </div>
                <a href="categories.php" class="analytics-link" id="cat-header-count">Categories →</a>
            </div>
            <div class="bar-chart-list" id="category-analytics-bars">
                <div style="font-size:13px; color:var(--gray-500);">Loading category analytics...</div>
            </div>
        </div>
    </div>
</div>

<!-- ================= ROW 3: SECONDARY ANALYTICS CHARTS ================= -->
<div class="analytics-grid">
    <!-- Registration Activity Timeline -->
    <div class="analytics-card">
        <div class="analytics-head">
            <div>
                <h3>Registration Trend</h3>
                <p>Partner signups grouped by registration date</p>
            </div>
            <span class="kpi-pill" id="trend-summary-pill">Recent Activity</span>
        </div>
        <div id="registration-trend-chart">
            <div style="font-size:13px; color:var(--gray-500); padding:30px 0; text-align:center;">Loading timeline...</div>
        </div>
    </div>

    <!-- District & Area Coverage -->
    <div class="analytics-card">
        <div class="analytics-head">
            <div>
                <h3>Regional / City Coverage</h3>
                <p>Click a region to filter matching service providers</p>
            </div>
            <span class="kpi-pill" id="region-summary-pill">0 Areas</span>
        </div>
        <div class="bar-chart-list" id="region-analytics-bars">
            <div style="font-size:13px; color:var(--gray-500); padding:30px 0; text-align:center;">Loading regional breakdown...</div>
        </div>
    </div>
</div>

<!-- ================= ROW 4: COMPACT CLICKABLE SECTION TILES ================= -->
<div class="quick-modules-grid">
    <a href="providers.php" class="module-tile">
        <div class="module-left">
            <div class="module-icon" style="background:#FFF7ED; color:#EA580C;">👥</div>
            <div>
                <div style="font-weight:700; font-size:14px; color:var(--dark);">Service Providers</div>
                <div style="font-size:12px; color:var(--gray-500);">KYC &amp; verification table</div>
            </div>
        </div>
        <span class="module-badge" id="mod-providers">-</span>
    </a>

    <a href="categories.php" class="module-tile">
        <div class="module-left">
            <div class="module-icon" style="background:#FEFCE8; color:#CA8A04;">🏷️</div>
            <div>
                <div style="font-weight:700; font-size:14px; color:var(--dark);">Service Categories</div>
                <div style="font-size:12px; color:var(--gray-500);">Manage partner skills</div>
            </div>
        </div>
        <span class="module-badge" id="mod-categories">-</span>
    </a>

    <a href="settings.php" class="module-tile">
        <div class="module-left">
            <div class="module-icon" style="background:#EFF6FF; color:#2563EB;">⚙️</div>
            <div>
                <div style="font-weight:700; font-size:14px; color:var(--dark);">App Settings</div>
                <div style="font-size:12px; color:var(--gray-500);" id="mod-settings-sub">Branding &amp; helpline</div>
            </div>
        </div>
        <span class="module-badge" style="background:#DBEAFE; color:#1D4ED8;" id="mod-settings">Live</span>
    </a>

    <a href="templates.php" class="module-tile">
        <div class="module-left">
            <div class="module-icon" style="background:#F5F3FF; color:#7C3AED;">🔔</div>
            <div>
                <div style="font-weight:700; font-size:14px; color:var(--dark);">Push Templates</div>
                <div style="font-size:12px; color:var(--gray-500);">FCM &amp; alert copy</div>
            </div>
        </div>
        <span class="module-badge" id="mod-templates">-</span>
    </a>
</div>

<script>
function pct(count, total) {
    if (!total) return 0;
    return Math.round((count / total) * 100);
}

function renderDonut(segments, total) {
    const svg = document.getElementById('pipeline-donut-svg');
    if (!svg) return;
    const r = 46;
    const cx = 60;
    const cy = 60;
    const circumference = 2 * Math.PI * r;

    let base = '<circle cx="60" cy="60" r="46" fill="none" stroke="#F1F5F9" stroke-width="14"></circle>';
    if (total > 0) {
        let offset = 0;
        segments.forEach(seg => {
            if (seg.count <= 0) return;
            const segLen = (seg.count / total) * circumference;
            const dash = `${segLen} ${circumference}`;
            base += `<circle cx="${cx}" cy="${cy}" r="${r}" fill="none" stroke="${seg.color}" stroke-width="14" stroke-dasharray="${dash}" stroke-dashoffset="${-offset}" stroke-linecap="butt" transform="rotate(-90 60 60)"></circle>`;
            offset += segLen;
        });
    }
    svg.innerHTML = base;
}

function hasKycDocs(p) {
    if (Array.isArray(p.documents) && p.documents.length > 0) return true;
    if (p.id_documents_json) {
        try {
            const arr = JSON.parse(p.id_documents_json);
            return Array.isArray(arr) && arr.length > 0;
        } catch (_) {}
    }
    return false;
}

async function loadAnalyticsDashboard() {
    try {
        const [provRes, catRes, tplRes, setRes] = await Promise.all([
            fetch(`${API_URL}?action=admin-list-providers`),
            fetch(`${API_URL}?action=admin-list-categories`),
            fetch(`${API_URL}?action=admin-list-notification-templates`),
            fetch(`${API_URL}?action=app_settings`)
        ]);

        const [provJson, catJson, tplJson, setJson] = await Promise.all([
            provRes.json().catch(() => null),
            catRes.json().catch(() => null),
            tplRes.json().catch(() => null),
            setRes.json().catch(() => null)
        ]);

        const providers = (provJson && provJson.success)
            ? (Array.isArray(provJson?.data?.providers) ? provJson.data.providers : (Array.isArray(provJson?.data) ? provJson.data : []))
            : [];
        const categories = (catJson && catJson.success)
            ? (Array.isArray(catJson?.data?.categories) ? catJson.data.categories : (Array.isArray(catJson?.data) ? catJson.data : []))
            : [];
        const templates = (tplJson && tplJson.success)
            ? (Array.isArray(tplJson?.data?.templates) ? tplJson.data.templates : (Array.isArray(tplJson?.data) ? tplJson.data : []))
            : [];

        const total = providers.length;
        const l1 = providers.filter(p => !p.verification_status || p.verification_status === 'pending_verification' || p.verification_status === 'pending').length;
        const l2 = providers.filter(p => p.verification_status === 'under_review').length;
        const verified = providers.filter(p => p.verification_status === 'verified').length;
        const rejected = providers.filter(p => p.verification_status === 'rejected').length;

        // 1. KPI Strip
        document.getElementById('dash-total').innerText = total;
        document.getElementById('dash-l1').innerText = l1;
        document.getElementById('dash-l2').innerText = l2;
        document.getElementById('dash-verified').innerText = verified;
        document.getElementById('dash-rejected').innerText = rejected;

        document.getElementById('kpi-l1-pill').innerText = `${pct(l1, total)}%`;
        document.getElementById('kpi-l2-pill').innerText = `${pct(l2, total)}%`;
        document.getElementById('kpi-ver-pill').innerText = `${pct(verified, total)}%`;
        document.getElementById('kpi-rej-pill').innerText = `${pct(rejected, total)}%`;
        document.getElementById('mod-providers').innerText = total;

        // 2. Donut & Pipeline Funnel
        const stages = [
            { label: 'L1: Pending PACS', count: l1, color: '#F59E0B', filter: 'pending_verification' },
            { label: 'L2: Ready for Admin', count: l2, color: '#8B5CF6', filter: 'under_review' },
            { label: 'Verified & Active', count: verified, color: '#10B981', filter: 'verified' },
            { label: 'Rejected', count: rejected, color: '#EF4444', filter: 'rejected' }
        ];
        renderDonut(stages, total);
        document.getElementById('donut-approval-rate').innerText = `${pct(verified, total)}%`;

        document.getElementById('pipeline-funnel-bars').innerHTML = stages.map(s => {
            const pVal = pct(s.count, total);
            return `
                <a href="providers.php?filter=${s.filter}" class="funnel-row">
                    <div class="funnel-meta">
                        <span class="funnel-label">
                            <span class="funnel-dot" style="background:${s.color};"></span>
                            ${s.label}
                        </span>
                        <span style="color:#0F172A;">${s.count} <span style="color:#64748B; font-weight:600;">(${pVal}%)</span></span>
                    </div>
                    <div class="funnel-track">
                        <div class="funnel-fill" style="width:${total > 0 && s.count > 0 ? Math.max(pVal, 4) : 0}%; background:${s.color};"></div>
                    </div>
                </a>
            `;
        }).join('');

        // Readiness Metrics
        const withDocs = providers.filter(hasKycDocs).length;
        const withBank = providers.filter(p => (p.bank_name && String(p.bank_name).trim() !== '') || (p.account_number && String(p.account_number).trim() !== '')).length;
        const distinctPacs = new Set(providers.map(p => (p.pacs_name || '').trim()).filter(Boolean)).size;

        document.getElementById('metric-kyc-rate').innerText = `${withDocs}/${total} (${pct(withDocs, total)}%)`;
        document.getElementById('metric-bank-rate').innerText = `${withBank}/${total} (${pct(withBank, total)}%)`;
        document.getElementById('metric-pacs-count').innerText = `${distinctPacs} Samiti`;

        // 3. Category Analytics
        document.getElementById('cat-header-count').innerText = `${categories.length} Categories →`;
        document.getElementById('mod-categories').innerText = categories.length;

        const skillCounts = new Map();
        categories.forEach(c => {
            if (c.name) skillCounts.set(c.name.trim(), 0);
        });
        providers.forEach(p => {
            if (!p.category) return;
            p.category.split(',').forEach(raw => {
                const name = raw.trim();
                if (!name) return;
                skillCounts.set(name, (skillCounts.get(name) || 0) + 1);
            });
        });

        const sortedCategories = Array.from(skillCounts.entries())
            .sort((a, b) => b[1] - a[1])
            .slice(0, 6);
        const maxCatVal = Math.max(1, ...sortedCategories.map(item => item[1]));

        const catBarsEl = document.getElementById('category-analytics-bars');
        if (sortedCategories.length === 0) {
            catBarsEl.innerHTML = '<div style="font-size:13px; color:var(--gray-500); padding:20px 0;">No categories available yet.</div>';
        } else {
            catBarsEl.innerHTML = sortedCategories.map(([catName, count]) => {
                const w = count > 0 ? Math.max(Math.round((count / maxCatVal) * 100), 6) : 0;
                return `
                    <a href="providers.php?q=${encodeURIComponent(catName)}" class="bar-row">
                        <div class="bar-top">
                            <span>${escapeHtml(catName)}</span>
                            <span>${count} partner${count === 1 ? '' : 's'}</span>
                        </div>
                        <div class="bar-track">
                            <div class="bar-fill" style="width:${w}%;"></div>
                        </div>
                    </a>
                `;
            }).join('');
        }

        // 4. Registration Timeline
        const dateCounts = new Map();
        providers.forEach(p => {
            if (!p.created_at) return;
            const datePart = String(p.created_at).split(' ')[0];
            if (!datePart) return;
            dateCounts.set(datePart, (dateCounts.get(datePart) || 0) + 1);
        });
        const sortedDates = Array.from(dateCounts.entries())
            .sort((a, b) => a[0].localeCompare(b[0]))
            .slice(-7);

        const trendEl = document.getElementById('registration-trend-chart');
        if (sortedDates.length === 0) {
            trendEl.innerHTML = '<div style="font-size:13px; color:var(--gray-500); padding:34px 0; text-align:center;">No registration dates available yet.</div>';
        } else {
            const maxDay = Math.max(1, ...sortedDates.map(d => d[1]));
            document.getElementById('trend-summary-pill').innerText = `${sortedDates.length} Active Day${sortedDates.length === 1 ? '' : 's'}`;
            const barsHtml = sortedDates.map(([d, cnt]) => {
                const h = Math.max(Math.round((cnt / maxDay) * 105), 14);
                return `
                    <div class="t-col" title="${escapeHtml(d)}: ${cnt} registrations">
                        <span class="t-count">${cnt}</span>
                        <div class="t-bar" style="height:${h}px;"></div>
                    </div>
                `;
            }).join('');
            const labelsHtml = sortedDates.map(([d]) => {
                const shortDate = d.length >= 10 ? d.slice(5) : d;
                return `<div class="t-label">${escapeHtml(shortDate)}</div>`;
            }).join('');
            trendEl.innerHTML = `<div class="timeline-bars">${barsHtml}</div><div class="t-labels">${labelsHtml}</div>`;
        }

        // 5. Regional / District Coverage
        const regionCounts = new Map();
        providers.forEach(p => {
            const region = (p.district_name || p.city || 'Unspecified').trim();
            regionCounts.set(region, (regionCounts.get(region) || 0) + 1);
        });
        const sortedRegions = Array.from(regionCounts.entries())
            .sort((a, b) => b[1] - a[1])
            .slice(0, 5);
        document.getElementById('region-summary-pill').innerText = `${regionCounts.size} Area${regionCounts.size === 1 ? '' : 's'}`;

        const regEl = document.getElementById('region-analytics-bars');
        if (sortedRegions.length === 0) {
            regEl.innerHTML = '<div style="font-size:13px; color:var(--gray-500); padding:34px 0; text-align:center;">No regional partner data yet.</div>';
        } else {
            const maxReg = Math.max(1, ...sortedRegions.map(r => r[1]));
            regEl.innerHTML = sortedRegions.map(([regName, cnt]) => {
                const w = Math.max(Math.round((cnt / maxReg) * 100), 8);
                return `
                    <a href="providers.php?q=${encodeURIComponent(regName)}" class="bar-row">
                        <div class="bar-top">
                            <span>📍 ${escapeHtml(regName)}</span>
                            <span>${cnt} (${pct(cnt, total)}%)</span>
                        </div>
                        <div class="bar-track">
                            <div class="bar-fill" style="width:${w}%; background: linear-gradient(90deg, #3B82F6 0%, #6366F1 100%);"></div>
                        </div>
                    </a>
                `;
            }).join('');
        }

        // 6. Templates & Settings Quick Badges
        const activeTpl = templates.filter(t => Number(t.is_active) === 1 || t.is_active === true).length;
        document.getElementById('mod-templates').innerText = `${activeTpl}/${templates.length} Active`;

        if (setJson && setJson.success && setJson.data) {
            if (setJson.data.support_helpline) {
                document.getElementById('mod-settings-sub').innerText = `Helpline: ${setJson.data.support_helpline}`;
            }
            if (setJson.data.app_name) {
                document.getElementById('mod-settings').innerText = setJson.data.app_name;
            }
        }
    } catch (e) {
        console.error('Analytics load error:', e);
    }
}

loadAnalyticsDashboard();
</script>

<?php require __DIR__ . '/includes/footer.php'; ?>
