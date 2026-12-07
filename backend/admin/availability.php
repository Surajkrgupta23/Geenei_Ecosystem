<?php
$activePage = 'availability';
$pageTitle = 'Slot & Radius Availability Checker';
$pageDesc = 'Test live hourly slot availability, provider service radius coverage, and auto-assign order';
require_once __DIR__ . '/includes/header.php';
?>

<!-- Filter Controls -->
<div class="card" style="padding:20px;margin-bottom:20px;">
    <div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:14px;align-items:end;">
        <div>
            <label style="display:block;font-size:12px;font-weight:700;color:var(--gray-500);margin-bottom:6px;">SERVICE CATEGORY</label>
            <select id="category-select" style="width:100%;padding:10px 12px;border:1px solid var(--gray-200);border-radius:8px;font-size:14px;background:#fff;">
                <option value="">Loading categories...</option>
            </select>
        </div>

        <div>
            <label style="display:block;font-size:12px;font-weight:700;color:var(--gray-500);margin-bottom:6px;">QUICK LOCATION PRESET</label>
            <select id="preset-select" onchange="applyPreset()" style="width:100%;padding:10px 12px;border:1px solid var(--gray-200);border-radius:8px;font-size:14px;background:#fff;">
                <option value="26.8467,80.9462">Lucknow — Hussainganj (26.8467, 80.9462)</option>
                <option value="26.8500,80.9960">Lucknow — Gomti Nagar (26.8500, 80.9960)</option>
                <option value="26.7922,82.1998">Ayodhya — Center (26.7922, 82.1998)</option>
                <option value="custom">Custom Coordinates</option>
            </select>
        </div>

        <div>
            <label style="display:block;font-size:12px;font-weight:700;color:var(--gray-500);margin-bottom:6px;">LATITUDE</label>
            <input type="number" step="0.0001" id="lat-input" value="26.8467" oninput="markCustomPreset()" style="width:100%;padding:10px 12px;border:1px solid var(--gray-200);border-radius:8px;font-size:14px;">
        </div>

        <div>
            <label style="display:block;font-size:12px;font-weight:700;color:var(--gray-500);margin-bottom:6px;">LONGITUDE</label>
            <input type="number" step="0.0001" id="lng-input" value="80.9462" oninput="markCustomPreset()" style="width:100%;padding:10px 12px;border:1px solid var(--gray-200);border-radius:8px;font-size:14px;">
        </div>

        <div>
            <label style="display:block;font-size:12px;font-weight:700;color:var(--gray-500);margin-bottom:6px;">DATE</label>
            <input type="date" id="date-input" value="<?= date('Y-m-d') ?>" style="width:100%;padding:10px 12px;border:1px solid var(--gray-200);border-radius:8px;font-size:14px;">
        </div>

        <div>
            <button onclick="checkAvailability()" style="width:100%;padding:11px 18px;background:var(--primary);color:#fff;border:none;border-radius:8px;cursor:pointer;font-weight:700;font-size:14px;">
                Check Availability
            </button>
        </div>
    </div>
</div>

<!-- DB Schema Warning Banner (shown when bookings table is not created yet) -->
<div id="bookings-warning" style="display:none;background:#FFFBEB;border:1px solid #FCD34D;color:#92400E;padding:12px 16px;border-radius:10px;margin-bottom:16px;font-size:13px;font-weight:600;">
    ⚠️ Live DB par <code>bookings</code> table abhi create nahi hui hai (<code>bookings_schema.sql</code> run karna baki hai). Abhi sirf verified providers, GPS distance aur radius check dikhaya ja raha hai (sabhi providers ko free maana gaya hai).
</div>

<!-- Summary Cards -->
<div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(200px,1fr));gap:16px;margin-bottom:20px;">
    <div class="card" style="padding:18px;">
        <div style="font-size:12px;color:var(--gray-500);font-weight:600;">CATEGORY PROVIDERS</div>
        <div id="sum-total" style="font-size:28px;font-weight:800;margin-top:6px;">-</div>
    </div>
    <div class="card" style="padding:18px;">
        <div style="font-size:12px;color:var(--success);font-weight:600;">VERIFIED &amp; IN RADIUS</div>
        <div id="sum-eligible" style="font-size:28px;font-weight:800;margin-top:6px;color:var(--success);">-</div>
    </div>
    <div class="card" style="padding:18px;">
        <div style="font-size:12px;color:var(--primary);font-weight:600;">OPEN SLOTS</div>
        <div id="sum-slots" style="font-size:28px;font-weight:800;margin-top:6px;color:var(--primary);">-</div>
    </div>
    <div class="card" style="padding:18px;">
        <div style="font-size:12px;color:var(--gray-500);font-weight:600;">NEAREST ELIGIBLE</div>
        <div id="sum-nearest" style="font-size:15px;font-weight:700;margin-top:8px;color:var(--dark);">-</div>
    </div>
</div>

<!-- Hourly Slots Grid -->
<div class="card" style="padding:20px;margin-bottom:20px;">
    <div style="display:flex;justify-content:space-between;align-items:center;flex-wrap:wrap;gap:10px;margin-bottom:16px;">
        <div>
            <h3 style="font-size:16px;font-weight:700;">Hourly Slots (9:00 AM – 7:00 PM)</h3>
            <p style="font-size:12px;color:var(--gray-500);margin-top:2px;">Customer app only shows green "Available" slots. Nearest free provider is auto-assigned first.</p>
        </div>
        <div style="display:flex;gap:12px;font-size:12px;font-weight:600;">
            <span style="color:var(--success);">● Available</span>
            <span style="color:var(--danger);">● Full / 0 Free</span>
            <span style="color:var(--gray-400);">● Past Hour</span>
        </div>
    </div>
    <div id="slots-grid" style="display:grid;grid-template-columns:repeat(auto-fill,minmax(190px,1fr));gap:12px;">
        <div style="color:var(--gray-400);font-size:14px;">Select a category and click Check Availability...</div>
    </div>
</div>

<!-- Provider Coverage & Radius Breakdown -->
<div class="card" style="padding:20px;">
    <h3 style="font-size:16px;font-weight:700;margin-bottom:4px;">Provider Radius &amp; Slot Breakdown</h3>
    <p style="font-size:12px;color:var(--gray-500);margin-bottom:16px;">All providers matching this category, sorted by Haversine distance from customer coordinates.</p>
    <div style="overflow-x:auto;">
        <table style="width:100%;border-collapse:collapse;font-size:14px;">
            <thead>
                <tr style="border-bottom:2px solid var(--gray-200);text-align:left;color:var(--gray-500);font-size:12px;text-transform:uppercase;">
                    <th style="padding:12px 10px;">Provider</th>
                    <th style="padding:12px 10px;">Verification</th>
                    <th style="padding:12px 10px;">Distance</th>
                    <th style="padding:12px 10px;">Set Radius</th>
                    <th style="padding:12px 10px;">Radius Check</th>
                    <th style="padding:12px 10px;">Booked Slots (Date)</th>
                    <th style="padding:12px 10px;">Eligibility</th>
                </tr>
            </thead>
            <tbody id="providers-tbody">
                <tr><td colspan="7" style="padding:24px;text-align:center;color:var(--gray-400);">Loading...</td></tr>
            </tbody>
        </table>
    </div>
</div>

<script>
const AVAIL_API = 'api/availability.php';

function formatHour(h) {
    const hr = parseInt(h, 10);
    const suffix = hr >= 12 ? 'PM' : 'AM';
    const h12 = hr % 12 === 0 ? 12 : hr % 12;
    return `${String(h12).padStart(2, '0')}:00 ${suffix}`;
}

function applyPreset() {
    const val = document.getElementById('preset-select').value;
    if (val === 'custom') return;
    const [lat, lng] = val.split(',');
    document.getElementById('lat-input').value = lat;
    document.getElementById('lng-input').value = lng;
    checkAvailability();
}

function markCustomPreset() {
    document.getElementById('preset-select').value = 'custom';
}

async function initPage() {
    const sel = document.getElementById('category-select');
    try {
        const res = await fetch(`${AVAIL_API}?action=categories`);
        const json = await res.json();
        if (json.success && json.data.categories.length) {
            sel.innerHTML = json.data.categories.map(c => `<option value="${c.id}">${c.name}</option>`).join('');
            checkAvailability();
        } else {
            sel.innerHTML = '<option value="">No active categories</option>';
            document.getElementById('providers-tbody').innerHTML = `<tr><td colspan="7" style="padding:24px;text-align:center;color:var(--danger);">${json.message || 'No categories found'}</td></tr>`;
        }
    } catch (e) {
        sel.innerHTML = '<option value="">Failed to load categories</option>';
        document.getElementById('providers-tbody').innerHTML = '<tr><td colspan="7" style="padding:24px;text-align:center;color:var(--danger);">Error loading categories API.</td></tr>';
    }
}

async function checkAvailability() {
    const categoryId = document.getElementById('category-select').value;
    const lat = document.getElementById('lat-input').value;
    const lng = document.getElementById('lng-input').value;
    const date = document.getElementById('date-input').value;
    if (!categoryId) return;

    document.getElementById('providers-tbody').innerHTML = '<tr><td colspan="7" style="padding:24px;text-align:center;color:var(--gray-400);">Checking availability...</td></tr>';

    const params = new URLSearchParams({
        action: 'check',
        category_id: categoryId,
        latitude: lat,
        longitude: lng,
        date: date
    });

    try {
        const res = await fetch(`${AVAIL_API}?${params.toString()}`);
        const json = await res.json();
        if (!json.success) {
            document.getElementById('providers-tbody').innerHTML = `<tr><td colspan="7" style="padding:24px;text-align:center;color:var(--danger);">${json.message || 'Failed to check availability'}</td></tr>`;
            return;
        }

        const d = json.data;
        document.getElementById('bookings-warning').style.display = d.bookings_table_ready === false ? 'block' : 'none';
        document.getElementById('sum-total').textContent = d.summary.total_category_providers;
        document.getElementById('sum-eligible').textContent = d.summary.eligible_providers;
        document.getElementById('sum-slots').textContent = d.summary.open_slots;
        document.getElementById('sum-nearest').textContent = d.summary.nearest_eligible
            ? `${d.summary.nearest_eligible.full_name} (${d.summary.nearest_eligible.distance_km} km)`
            : 'None in radius';

        renderSlots(d.slots);
        renderProviders(d.providers);
    } catch (e) {
        document.getElementById('providers-tbody').innerHTML = '<tr><td colspan="7" style="padding:24px;text-align:center;color:var(--danger);">Network/API error while checking availability.</td></tr>';
    }
}

function renderSlots(slots) {
    const grid = document.getElementById('slots-grid');
    grid.innerHTML = slots.map(s => {
        let bg = '#FEF2F2', border = '#FECACA', badgeBg = '#FEE2E2', badgeColor = '#B91C1C', label = '0 Free';
        if (s.status === 'available') {
            bg = '#ECFDF5'; border = '#A7F3D0'; badgeBg = '#D1FAE5'; badgeColor = '#047857';
            label = `${s.available_providers} Free`;
        } else if (s.status === 'past') {
            bg = '#F8FAFC'; border = '#E2E8F0'; badgeBg = '#E2E8F0'; badgeColor = '#64748B';
            label = 'Past Hour';
        }

        const winnerHtml = s.auto_assign_winner
            ? `<div style="margin-top:8px;font-size:12px;color:#065F46;">
                   <strong>Auto-Assign #1:</strong> ${s.auto_assign_winner.full_name}<br>
                   <span style="color:#047857;">${s.auto_assign_winner.distance_km} km away (radius ${s.auto_assign_winner.radius_km} km)</span>
               </div>`
            : `<div style="margin-top:8px;font-size:12px;color:#64748B;">${s.status === 'past' ? 'Time already passed today' : 'No free provider in radius'}</div>`;

        return `
            <div style="background:${bg};border:1px solid ${border};border-radius:12px;padding:14px;">
                <div style="display:flex;justify-content:space-between;align-items:center;">
                    <span style="font-weight:800;font-size:15px;color:#0F172A;">${formatHour(s.hour)}</span>
                    <span style="background:${badgeBg};color:${badgeColor};padding:3px 9px;border-radius:999px;font-size:11px;font-weight:700;">${label}</span>
                </div>
                ${winnerHtml}
            </div>
        `;
    }).join('');
}

function renderProviders(providers) {
    const tbody = document.getElementById('providers-tbody');
    if (!providers.length) {
        tbody.innerHTML = '<tr><td colspan="7" style="padding:24px;text-align:center;color:var(--gray-400);">No providers found for this category.</td></tr>';
        return;
    }

    tbody.innerHTML = providers.map(p => {
        const distText = p.distance_km !== null ? `${p.distance_km} km` : 'No GPS';
        const radiusBadge = p.distance_km === null
            ? '<span style="color:#94A3B8;font-weight:600;">No Location</span>'
            : (p.within_radius
                ? '<span style="background:#D1FAE5;color:#047857;padding:4px 9px;border-radius:999px;font-size:12px;font-weight:600;">Within Radius</span>'
                : '<span style="background:#FEE2E2;color:#B91C1C;padding:4px 9px;border-radius:999px;font-size:12px;font-weight:600;">Outside Radius</span>');

        const verifColor = p.verification_status === 'verified' ? '#047857' : '#B45309';
        const verifBg = p.verification_status === 'verified' ? '#D1FAE5' : '#FEF3C7';

        const bookedHtml = p.booked_hours.length
            ? p.booked_hours.map(hr => `<span style="display:inline-block;background:#FFF0E6;color:#D44E00;padding:2px 7px;border-radius:6px;font-size:11px;font-weight:700;margin:2px;">${formatHour(hr)}</span>`).join('')
            : '<span style="color:var(--gray-400);font-size:12px;">All free</span>';

        const eligHtml = p.eligible
            ? '<span style="background:#D1FAE5;color:#047857;padding:4px 10px;border-radius:999px;font-size:12px;font-weight:700;">Eligible</span>'
            : `<span style="background:#FEE2E2;color:#B91C1C;padding:4px 10px;border-radius:999px;font-size:12px;font-weight:600;">Excluded: ${p.exclusion_reason}</span>`;

        return `
            <tr style="border-bottom:1px solid var(--gray-100);">
                <td style="padding:12px 10px;">
                    <div style="font-weight:700;">${p.full_name}</div>
                    <div style="font-size:12px;color:var(--gray-500);">${p.phone || '-'}</div>
                </td>
                <td style="padding:12px 10px;">
                    <span style="background:${verifBg};color:${verifColor};padding:4px 9px;border-radius:999px;font-size:12px;font-weight:600;">${p.verification_status}</span>
                </td>
                <td style="padding:12px 10px;font-weight:700;">${distText}</td>
                <td style="padding:12px 10px;">${p.radius_km} km</td>
                <td style="padding:12px 10px;">${radiusBadge}</td>
                <td style="padding:12px 10px;">${bookedHtml}</td>
                <td style="padding:12px 10px;">${eligHtml}</td>
            </tr>
        `;
    }).join('');
}

initPage();
</script>

<?php require_once __DIR__ . '/includes/footer.php'; ?>
