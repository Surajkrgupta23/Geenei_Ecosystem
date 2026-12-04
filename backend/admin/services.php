<?php
$activePage = 'services';
$pageTitle = 'Services & Pricing';
$pageDesc = 'Manage category-wise services, images, pricing, and price change history';
require __DIR__ . '/includes/header.php';
?>
<div id="view-services">
    <div class="content-card">
        <div class="card-header" style="display:flex; justify-content:space-between; align-items:center; flex-wrap:wrap; gap:12px;">
            <div class="card-title">
                <h3>Master Services</h3>
                <p>Add services under categories, upload app display images, and track every price change</p>
            </div>
            <div style="display:flex; gap:10px; align-items:center;">
                <select id="filter-category" class="modal-input" style="width:200px; padding:8px 12px;" onchange="loadServices()">
                    <option value="">All Categories</option>
                </select>
                <button class="btn-action-primary" onclick="openServiceModal()">
                    ➕ Add New Service
                </button>
            </div>
        </div>

        <div class="table-responsive">
            <table>
                <thead>
                    <tr>
                        <th>Image</th>
                        <th>Service Name</th>
                        <th>Category</th>
                        <th>Base Price</th>
                        <th>Type</th>
                        <th>Tax %</th>
                        <th>Status</th>
                        <th>Actions</th>
                    </tr>
                </thead>
                <tbody id="services-table-body">
                    <tr>
                        <td colspan="8" class="empty-state">Loading services...</td>
                    </tr>
                </tbody>
            </table>
        </div>
    </div>
</div>

<!-- Modal: Add / Edit Service -->
<div id="service-modal" class="modal-overlay">
    <div class="modal" style="max-width:600px;">
        <div class="modal-header">
            <h3 id="service-modal-title">➕ Add New Service</h3>
            <button class="modal-close" onclick="closeServiceModal()">&times;</button>
        </div>
        <form id="service-form" onsubmit="submitService(event)">
            <input type="hidden" id="srv-id">
            <div style="display:grid; grid-template-columns:1fr 1fr; gap:12px;">
                <div class="modal-group">
                    <label for="srv-category">Category *</label>
                    <select id="srv-category" class="modal-input" required></select>
                </div>
                <div class="modal-group">
                    <label for="srv-name">Service Name *</label>
                    <input type="text" id="srv-name" class="modal-input" placeholder="e.g. AC Split Service" required>
                </div>
            </div>

            <div style="display:grid; grid-template-columns:1fr 1fr 1fr; gap:12px;">
                <div class="modal-group">
                    <label for="srv-price">Base Price (₹) *</label>
                    <input type="number" step="0.01" min="0" id="srv-price" class="modal-input" placeholder="499.00" required>
                </div>
                <div class="modal-group">
                    <label for="srv-type">Pricing Type</label>
                    <select id="srv-type" class="modal-input">
                        <option value="fixed">Fixed</option>
                        <option value="hourly">Hourly</option>
                        <option value="starting_from">Starting From</option>
                    </select>
                </div>
                <div class="modal-group">
                    <label for="srv-tax">Tax / GST (%)</label>
                    <input type="number" step="0.01" min="0" max="100" id="srv-tax" class="modal-input" value="0.00">
                </div>
            </div>

            <div style="display:grid; grid-template-columns:1fr 1fr; gap:12px;">
                <div class="modal-group">
                    <label for="srv-duration">Duration (Minutes)</label>
                    <input type="number" min="0" id="srv-duration" class="modal-input" placeholder="e.g. 60">
                </div>
                <div class="modal-group">
                    <label for="srv-order">Display Order</label>
                    <input type="number" id="srv-order" class="modal-input" value="0">
                </div>
            </div>

            <div class="modal-group">
                <label for="srv-image">Service Image (JPG, PNG, WEBP)</label>
                <input type="file" id="srv-image" class="modal-input" accept=".jpg,.jpeg,.png,.webp">
                <div id="srv-image-preview" style="margin-top:8px;"></div>
            </div>

            <div class="modal-group">
                <label for="srv-desc">Description</label>
                <textarea id="srv-desc" class="modal-textarea" rows="2" placeholder="What is included in this service?"></textarea>
            </div>

            <div class="modal-group" id="srv-reason-group" style="display:none;">
                <label for="srv-reason">Price Change Reason (for Audit Log)</label>
                <input type="text" id="srv-reason" class="modal-input" placeholder="e.g. Seasonal revision, Festival surge">
            </div>

            <div class="modal-footer">
                <button type="button" class="btn-cancel" onclick="closeServiceModal()">Cancel</button>
                <button type="submit" class="btn-action-primary" id="btn-save-srv">Save Service</button>
            </div>
        </form>
    </div>
</div>

<!-- Modal: Price History Logs -->
<div id="price-logs-modal" class="modal-overlay">
    <div class="modal" style="max-width:650px;">
        <div class="modal-header">
            <h3 id="logs-modal-title">📈 Price Change History</h3>
            <button class="modal-close" onclick="closePriceLogsModal()">&times;</button>
        </div>
        <div class="table-responsive" style="max-height:400px; overflow-y:auto;">
            <table>
                <thead>
                    <tr>
                        <th>Old Price</th>
                        <th>New Price</th>
                        <th>Type</th>
                        <th>Reason</th>
                        <th>Date</th>
                    </tr>
                </thead>
                <tbody id="price-logs-body">
                    <tr><td colspan="5" class="empty-state">Loading logs...</td></tr>
                </tbody>
            </table>
        </div>
        <div class="modal-footer">
            <button type="button" class="btn-cancel" onclick="closePriceLogsModal()">Close</button>
        </div>
    </div>
</div>

<script>
    let allServices = [];
    let categoriesList = [];

    async function initServicesPage() {
        await loadCategoriesDropdown();
        await loadServices();
    }

    async function loadCategoriesDropdown() {
        try {
            const res = await fetch(`${API_URL}?action=admin-list-categories`);
            const result = await res.json();
            if (result.success) {
                categoriesList = result.data.categories || [];
                const filterSel = document.getElementById('filter-category');
                const modalSel = document.getElementById('srv-category');
                filterSel.innerHTML = '<option value="">All Categories</option>';
                modalSel.innerHTML = '<option value="">Select Category</option>';
                categoriesList.forEach(c => {
                    filterSel.innerHTML += `<option value="${c.id}">${c.icon || ''} ${c.name}</option>`;
                    modalSel.innerHTML += `<option value="${c.id}">${c.icon || ''} ${c.name}</option>`;
                });
            }
        } catch (e) { console.error(e); }
    }

    async function loadServices() {
        const catId = document.getElementById('filter-category').value;
        const url = catId ? `${API_URL}?action=admin-list-services&category_id=${catId}` : `${API_URL}?action=admin-list-services`;
        try {
            const res = await fetch(url);
            const result = await res.json();
            if (result.success) {
                allServices = result.data.services || [];
                const badge = document.getElementById('side-count-services');
                if (badge) badge.innerText = allServices.length;
                renderServicesTable();
            }
        } catch (e) {
            console.error(e);
        }
    }

    function renderServicesTable() {
        const tbody = document.getElementById('services-table-body');
        if (!allServices.length) {
            tbody.innerHTML = '<tr><td colspan="8" class="empty-state">No services found. Click "Add New Service" to create one.</td></tr>';
            return;
        }
        tbody.innerHTML = allServices.map(s => {
            const imgHtml = s.image_url
                ? `<img src="../${s.image_url}" alt="${s.name}" style="width:44px;height:44px;object-fit:cover;border-radius:8px;border:1px solid #e2e8f0;">`
                : `<div style="width:44px;height:44px;border-radius:8px;background:#f1f5f9;display:flex;align-items:center;justify-content:center;font-size:18px;">🛠️</div>`;
            const statusBadge = Number(s.is_active) === 1
                ? `<span class="badge badge-approved" style="cursor:pointer;" onclick="toggleService(${s.id})">Active</span>`
                : `<span class="badge badge-rejected" style="cursor:pointer;" onclick="toggleService(${s.id})">Inactive</span>`;

            return `
                <tr>
                    <td>${imgHtml}</td>
                    <td><strong>${s.name}</strong><br><small style="color:#64748b;">${s.duration_minutes ? s.duration_minutes + ' mins' : ''}</small></td>
                    <td>${s.category_icon || ''} ${s.category_name}</td>
                    <td><strong>₹${parseFloat(s.base_price).toFixed(2)}</strong></td>
                    <td><span style="text-transform:capitalize;">${s.pricing_type.replace('_', ' ')}</span></td>
                    <td>${parseFloat(s.tax_percentage).toFixed(2)}%</td>
                    <td>${statusBadge}</td>
                    <td style="white-space:nowrap;">
                        <button class="btn-sm" onclick="editService(${s.id})" title="Edit">✏️</button>
                        <button class="btn-sm" onclick="viewPriceLogs(${s.id}, '${s.name.replace(/'/g, "\\'")}')" title="Price History">📈</button>
                        <button class="btn-sm" onclick="deleteService(${s.id})" title="Delete" style="color:#ef4444;">🗑️</button>
                    </td>
                </tr>
            `;
        }).join('');
    }

    function openServiceModal() {
        document.getElementById('service-form').reset();
        document.getElementById('srv-id').value = '';
        document.getElementById('srv-image-preview').innerHTML = '';
        document.getElementById('srv-reason-group').style.display = 'none';
        document.getElementById('service-modal-title').innerText = '➕ Add New Service';
        document.getElementById('service-modal').classList.add('active');
    }

    function closeServiceModal() {
        document.getElementById('service-modal').classList.remove('active');
    }

    function editService(id) {
        const s = allServices.find(x => Number(x.id) === Number(id));
        if (!s) return;
        document.getElementById('srv-id').value = s.id;
        document.getElementById('srv-category').value = s.category_id;
        document.getElementById('srv-name').value = s.name;
        document.getElementById('srv-price').value = s.base_price;
        document.getElementById('srv-type').value = s.pricing_type;
        document.getElementById('srv-tax').value = s.tax_percentage;
        document.getElementById('srv-duration').value = s.duration_minutes || '';
        document.getElementById('srv-order').value = s.display_order || 0;
        document.getElementById('srv-desc').value = s.description || '';
        document.getElementById('srv-reason').value = '';
        document.getElementById('srv-reason-group').style.display = 'block';
        document.getElementById('srv-image-preview').innerHTML = s.image_url
            ? `<img src="../${s.image_url}" style="height:60px;border-radius:8px;border:1px solid #e2e8f0;">`
            : '';
        document.getElementById('service-modal-title').innerText = '✏️ Edit Service';
        document.getElementById('service-modal').classList.add('active');
    }

    async function submitService(e) {
        e.preventDefault();
        const btn = document.getElementById('btn-save-srv');
        btn.disabled = true;
        btn.innerText = 'Saving...';

        const fd = new FormData();
        const id = document.getElementById('srv-id').value;
        if (id) fd.append('id', id);
        fd.append('category_id', document.getElementById('srv-category').value);
        fd.append('name', document.getElementById('srv-name').value);
        fd.append('base_price', document.getElementById('srv-price').value);
        fd.append('pricing_type', document.getElementById('srv-type').value);
        fd.append('tax_percentage', document.getElementById('srv-tax').value);
        fd.append('duration_minutes', document.getElementById('srv-duration').value);
        fd.append('display_order', document.getElementById('srv-order').value);
        fd.append('description', document.getElementById('srv-desc').value);
        fd.append('reason', document.getElementById('srv-reason').value);

        const imgFile = document.getElementById('srv-image').files[0];
        if (imgFile) fd.append('image', imgFile);

        try {
            const res = await fetch(`${API_URL}?action=admin-save-service`, {
                method: 'POST',
                body: fd
            });
            const result = await res.json();
            if (result.success) {
                closeServiceModal();
                await loadServices();
            } else {
                alert(result.message || 'Failed to save service');
            }
        } catch (err) {
            alert('Error saving service');
        } finally {
            btn.disabled = false;
            btn.innerText = 'Save Service';
        }
    }

    async function toggleService(id) {
        await fetch(`${API_URL}?action=admin-toggle-service`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ id })
        });
        await loadServices();
    }

    async function deleteService(id) {
        if (!confirm('Are you sure you want to delete this service?')) return;
        await fetch(`${API_URL}?action=admin-delete-service`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify({ id })
        });
        await loadServices();
    }

    async function viewPriceLogs(serviceId, serviceName) {
        document.getElementById('logs-modal-title').innerText = `📈 Price History: ${serviceName}`;
        document.getElementById('price-logs-body').innerHTML = '<tr><td colspan="5" class="empty-state">Loading...</td></tr>';
        document.getElementById('price-logs-modal').classList.add('active');

        try {
            const res = await fetch(`${API_URL}?action=admin-service-price-logs&service_id=${serviceId}`);
            const result = await res.json();
            const logs = result.data?.logs || [];
            if (!logs.length) {
                document.getElementById('price-logs-body').innerHTML = '<tr><td colspan="5" class="empty-state">No price logs found.</td></tr>';
                return;
            }
            document.getElementById('price-logs-body').innerHTML = logs.map(l => `
                <tr>
                    <td>${l.old_price !== null ? '₹' + parseFloat(l.old_price).toFixed(2) : '-'}</td>
                    <td><strong>₹${parseFloat(l.new_price).toFixed(2)}</strong></td>
                    <td><span class="badge">${l.change_type.replace('_', ' ')}</span></td>
                    <td>${l.reason || '-'}</td>
                    <td>${l.created_at}</td>
                </tr>
            `).join('');
        } catch (e) {
            document.getElementById('price-logs-body').innerHTML = '<tr><td colspan="5" class="empty-state">Failed to load logs.</td></tr>';
        }
    }

    function closePriceLogsModal() {
        document.getElementById('price-logs-modal').classList.remove('active');
    }

    document.addEventListener('DOMContentLoaded', initServicesPage);
</script>
<?php require __DIR__ . '/includes/footer.php'; ?>
