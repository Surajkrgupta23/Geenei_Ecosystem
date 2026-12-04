<?php
$activePage = 'bookings';
$pageTitle = 'Bookings Management';
$pageDesc = 'View and manage customer service bookings, assignments, and payment status';
require_once __DIR__ . '/includes/header.php';
?>

<div class="stats-grid" style="display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:16px;margin-bottom:24px;">
    <div class="card" style="padding:18px;">
        <div style="font-size:12px;color:var(--gray-500);font-weight:600;">TOTAL BOOKINGS</div>
        <div id="stat-all" style="font-size:28px;font-weight:800;margin-top:6px;">-</div>
    </div>
    <div class="card" style="padding:18px;">
        <div style="font-size:12px;color:var(--warning);font-weight:600;">PENDING ASSIGN</div>
        <div id="stat-pending" style="font-size:28px;font-weight:800;margin-top:6px;">-</div>
    </div>
    <div class="card" style="padding:18px;">
        <div style="font-size:12px;color:var(--primary);font-weight:600;">ACTIVE / IN PROGRESS</div>
        <div id="stat-active" style="font-size:28px;font-weight:800;margin-top:6px;">-</div>
    </div>
    <div class="card" style="padding:18px;">
        <div style="font-size:12px;color:var(--success);font-weight:600;">COMPLETED</div>
        <div id="stat-completed" style="font-size:28px;font-weight:800;margin-top:6px;">-</div>
    </div>
    <div class="card" style="padding:18px;">
        <div style="font-size:12px;color:var(--danger);font-weight:600;">CANCELLED</div>
        <div id="stat-cancelled" style="font-size:28px;font-weight:800;margin-top:6px;">-</div>
    </div>
</div>

<div class="card" style="padding:20px;">
    <div style="display:flex;flex-wrap:wrap;gap:12px;justify-content:space-between;align-items:center;margin-bottom:18px;">
        <div style="display:flex;gap:8px;flex-wrap:wrap;" id="status-tabs">
            <button class="btn-filter active" data-status="all" onclick="setStatusFilter('all', this)">All</button>
            <button class="btn-filter" data-status="pending_assign" onclick="setStatusFilter('pending_assign', this)">Pending Assign</button>
            <button class="btn-filter" data-status="assigned" onclick="setStatusFilter('assigned', this)">Assigned</button>
            <button class="btn-filter" data-status="in_progress" onclick="setStatusFilter('in_progress', this)">In Progress</button>
            <button class="btn-filter" data-status="completed" onclick="setStatusFilter('completed', this)">Completed</button>
            <button class="btn-filter" data-status="cancelled" onclick="setStatusFilter('cancelled', this)">Cancelled</button>
        </div>
        <div style="display:flex;gap:8px;">
            <input type="text" id="search-input" placeholder="Search code, customer, provider..." style="padding:8px 12px;border:1px solid var(--gray-200);border-radius:8px;min-width:240px;">
            <button onclick="loadBookings()" style="padding:8px 16px;background:var(--primary);color:#fff;border:none;border-radius:8px;cursor:pointer;font-weight:600;">Search</button>
        </div>
    </div>

    <div style="overflow-x:auto;">
        <table style="width:100%;border-collapse:collapse;font-size:14px;">
            <thead>
                <tr style="border-bottom:2px solid var(--gray-200);text-align:left;color:var(--gray-500);font-size:12px;text-transform:uppercase;">
                    <th style="padding:12px 10px;">Code</th>
                    <th style="padding:12px 10px;">Customer</th>
                    <th style="padding:12px 10px;">Category</th>
                    <th style="padding:12px 10px;">Provider</th>
                    <th style="padding:12px 10px;">Schedule</th>
                    <th style="padding:12px 10px;">Amount</th>
                    <th style="padding:12px 10px;">Payment</th>
                    <th style="padding:12px 10px;">Status</th>
                    <th style="padding:12px 10px;">Action</th>
                </tr>
            </thead>
            <tbody id="bookings-tbody">
                <tr><td colspan="9" style="padding:24px;text-align:center;color:var(--gray-400);">Loading bookings...</td></tr>
            </tbody>
        </table>
    </div>
</div>

<!-- Detail & Status Modal -->
<div id="booking-modal" style="display:none;position:fixed;inset:0;background:rgba(15,23,42,0.55);z-index:999;align-items:center;justify-content:center;padding:16px;">
    <div style="background:#fff;border-radius:14px;max-width:640px;width:100%;max-height:90vh;overflow-y:auto;padding:24px;box-shadow:0 20px 40px rgba(0,0,0,0.2);">
        <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:16px;">
            <h3 id="modal-title" style="font-size:18px;font-weight:700;">Booking Details</h3>
            <button onclick="closeModal()" style="background:none;border:none;font-size:20px;cursor:pointer;color:var(--gray-500);">&times;</button>
        </div>
        <div id="modal-body" style="font-size:14px;line-height:1.6;"></div>
    </div>
</div>

<style>
.btn-filter {
    padding: 7px 14px;
    border: 1px solid var(--gray-200);
    background: #fff;
    border-radius: 8px;
    cursor: pointer;
    font-size: 13px;
    font-weight: 600;
    color: var(--gray-500);
}
.btn-filter.active {
    background: var(--primary);
    color: #fff;
    border-color: var(--primary);
}
.status-pill {
    display: inline-block;
    padding: 4px 10px;
    border-radius: 999px;
    font-size: 12px;
    font-weight: 600;
    text-transform: capitalize;
}
</style>

<script>
const BOOKINGS_API = 'api/bookings.php';
let currentStatus = 'all';

function setStatusFilter(status, btn) {
    currentStatus = status;
    document.querySelectorAll('#status-tabs .btn-filter').forEach(b => b.classList.remove('active'));
    btn.classList.add('active');
    loadBookings();
}

function formatSlot(hour) {
    const h = parseInt(hour, 10);
    const suffix = h >= 12 ? 'PM' : 'AM';
    const h12 = h % 12 === 0 ? 12 : h % 12;
    return `${h12}:00 ${suffix}`;
}

function statusBadge(status) {
    const colors = {
        pending_assign: 'background:#FEF3C7;color:#92400E;',
        assigned: 'background:#DBEAFE;color:#1E40AF;',
        accepted: 'background:#DBEAFE;color:#1E40AF;',
        on_the_way: 'background:#E0E7FF;color:#3730A3;',
        arrived: 'background:#E0E7FF;color:#3730A3;',
        in_progress: 'background:#FFF0E6;color:#D44E00;',
        completed: 'background:#D1FAE5;color:#065F46;',
        cancelled: 'background:#FEE2E2;color:#991B1B;'
    };
    const style = colors[status] || 'background:#F1F5F9;color:#475569;';
    return `<span class="status-pill" style="${style}">${status.replace(/_/g, ' ')}</span>`;
}

async function loadBookings() {
    const search = document.getElementById('search-input').value.trim();
    const tbody = document.getElementById('bookings-tbody');
    tbody.innerHTML = '<tr><td colspan="9" style="padding:24px;text-align:center;color:var(--gray-400);">Loading...</td></tr>';

    try {
        const res = await fetch(`${BOOKINGS_API}?action=list&status=${encodeURIComponent(currentStatus)}&search=${encodeURIComponent(search)}`);
        const json = await res.json();
        if (!json.success) {
            tbody.innerHTML = `<tr><td colspan="9" style="padding:24px;text-align:center;color:var(--danger);">${json.message}</td></tr>`;
            return;
        }

        const counts = json.data.counts || {};
        document.getElementById('stat-all').textContent = counts.all ?? 0;
        document.getElementById('stat-pending').textContent = counts.pending_assign ?? 0;
        document.getElementById('stat-active').textContent = counts.active ?? 0;
        document.getElementById('stat-completed').textContent = counts.completed ?? 0;
        document.getElementById('stat-cancelled').textContent = counts.cancelled ?? 0;

        const rows = json.data.bookings || [];
        if (rows.length === 0) {
            tbody.innerHTML = '<tr><td colspan="9" style="padding:24px;text-align:center;color:var(--gray-400);">No bookings found.</td></tr>';
            return;
        }

        tbody.innerHTML = rows.map(b => `
            <tr style="border-bottom:1px solid var(--gray-100);">
                <td style="padding:12px 10px;font-weight:700;">${b.booking_code}</td>
                <td style="padding:12px 10px;">
                    <div>${b.customer_name || 'N/A'}</div>
                    <div style="font-size:12px;color:var(--gray-500);">${b.customer_phone || ''}</div>
                </td>
                <td style="padding:12px 10px;">${b.category_name || '-'}</td>
                <td style="padding:12px 10px;">
                    <div>${b.provider_name || '<span style="color:var(--gray-400);">Unassigned</span>'}</div>
                    <div style="font-size:12px;color:var(--gray-500);">${b.provider_phone || ''}</div>
                </td>
                <td style="padding:12px 10px;">
                    <div>${b.scheduled_date}</div>
                    <div style="font-size:12px;color:var(--gray-500);">${formatSlot(b.slot_hour)}</div>
                </td>
                <td style="padding:12px 10px;font-weight:700;">₹${parseFloat(b.total_amount).toFixed(2)}</td>
                <td style="padding:12px 10px;">
                    <span style="text-transform:uppercase;font-size:12px;font-weight:600;">${b.payment_method}</span>
                    <div style="font-size:11px;color:${b.payment_status === 'paid' ? 'var(--success)' : 'var(--warning)'};font-weight:700;">${b.payment_status}</div>
                </td>
                <td style="padding:12px 10px;">${statusBadge(b.status)}</td>
                <td style="padding:12px 10px;">
                    <button onclick="viewBooking(${b.id})" style="padding:6px 12px;background:var(--gray-100);border:1px solid var(--gray-200);border-radius:6px;cursor:pointer;font-weight:600;font-size:12px;">Manage</button>
                </td>
            </tr>
        `).join('');
    } catch (err) {
        tbody.innerHTML = '<tr><td colspan="9" style="padding:24px;text-align:center;color:var(--danger);">Failed to load bookings.</td></tr>';
    }
}

async function viewBooking(id) {
    const modal = document.getElementById('booking-modal');
    const body = document.getElementById('modal-body');
    modal.style.display = 'flex';
    body.innerHTML = 'Loading details...';

    const res = await fetch(`${BOOKINGS_API}?action=detail&id=${id}`);
    const json = await res.json();
    if (!json.success) {
        body.innerHTML = `<p style="color:var(--danger);">${json.message}</p>`;
        return;
    }

    const b = json.data.booking;
    document.getElementById('modal-title').textContent = `Booking ${b.booking_code}`;

    const itemsHtml = (b.items || []).map(it => `
        <div style="display:flex;justify-content:space-between;padding:6px 0;border-bottom:1px dashed var(--gray-200);">
            <span>${it.service_name_snapshot} &times; ${it.quantity}</span>
            <strong>₹${parseFloat(it.line_total).toFixed(2)}</strong>
        </div>
    `).join('');

    body.innerHTML = `
        <div style="display:grid;grid-template-columns:1fr 1fr;gap:12px;margin-bottom:16px;background:var(--gray-50);padding:12px;border-radius:8px;">
            <div><strong>Customer:</strong><br>${b.customer_name || 'N/A'} (${b.customer_phone || ''})</div>
            <div><strong>Provider:</strong><br>${b.provider_name || 'Unassigned'}</div>
            <div><strong>Schedule:</strong><br>${b.scheduled_date} at ${formatSlot(b.slot_hour)}</div>
            <div><strong>Start OTP:</strong><br><span style="font-family:monospace;font-weight:700;font-size:16px;">${b.start_otp}</span></div>
        </div>
        <div style="margin-bottom:16px;"><strong>Address:</strong><br>${b.service_address}</div>
        <div style="margin-bottom:16px;">
            <strong>Services:</strong>
            <div style="margin-top:6px;">${itemsHtml || 'No items'}</div>
            <div style="display:flex;justify-content:space-between;margin-top:8px;font-size:16px;">
                <strong>Total</strong>
                <strong>₹${parseFloat(b.total_amount).toFixed(2)}</strong>
            </div>
        </div>
        <div style="border-top:1px solid var(--gray-200);padding-top:16px;display:flex;gap:10px;flex-wrap:wrap;align-items:center;">
            <select id="edit-status" style="padding:8px 10px;border:1px solid var(--gray-200);border-radius:8px;">
                ${['pending_assign','assigned','accepted','on_the_way','arrived','in_progress','completed','cancelled'].map(s => `<option value="${s}" ${b.status === s ? 'selected' : ''}>${s.replace(/_/g, ' ')}</option>`).join('')}
            </select>
            <select id="edit-payment" style="padding:8px 10px;border:1px solid var(--gray-200);border-radius:8px;">
                <option value="pending" ${b.payment_status === 'pending' ? 'selected' : ''}>Payment: Pending</option>
                <option value="paid" ${b.payment_status === 'paid' ? 'selected' : ''}>Payment: Paid</option>
            </select>
            <button onclick="saveBookingStatus(${b.id})" style="padding:8px 16px;background:var(--primary);color:#fff;border:none;border-radius:8px;cursor:pointer;font-weight:600;">Update</button>
        </div>
    `;
}

async function saveBookingStatus(id) {
    const status = document.getElementById('edit-status').value;
    const payment_status = document.getElementById('edit-payment').value;
    const res = await fetch(`${BOOKINGS_API}?action=update_status`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ id, status, payment_status })
    });
    const json = await res.json();
    if (json.success) {
        closeModal();
        loadBookings();
    } else {
        alert(json.message || 'Update failed');
    }
}

function closeModal() {
    document.getElementById('booking-modal').style.display = 'none';
}

document.getElementById('search-input').addEventListener('keydown', e => {
    if (e.key === 'Enter') loadBookings();
});

loadBookings();
</script>

<?php require_once __DIR__ . '/includes/footer.php'; ?>
