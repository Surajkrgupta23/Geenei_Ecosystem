<?php
$activePage = 'categories';
$pageTitle = 'Service Categories';
$pageDesc = 'Manage service categories available for partners';
require __DIR__ . '/includes/header.php';
?>
            <div id="view-categories">
                <div class="content-card">
                    <div class="card-header">
                        <div class="card-title">
                            <h3>Master Service Categories</h3>
                            <p>These master categories feed the registration skill selection across all 3 apps</p>
                        </div>
                        <button class="btn-action-primary" onclick="openAddCategoryModal()">
                            ➕ Add New Category
                        </button>
                    </div>

                    <div class="table-responsive">
                        <table>
                            <thead>
                                <tr>
                                    <th>S.No</th>
                                    <th>Icon</th>
                                    <th>Category Name</th>
                                    <th>Description</th>
                                    <th>Status</th>
                                    <th>Created Date</th>
                                    <th>Action</th>
                                </tr>
                            </thead>
                            <tbody id="categories-table-body">
                                <tr>
                                    <td colspan="7" class="empty-state">Loading categories...</td>
                                </tr>
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

            <!-- View: Notification Templates -->
    <div id="category-modal" class="modal-overlay">
        <div class="modal">
            <div class="modal-header">
                <h3 id="cat-modal-title">➕ Add New Service Category</h3>
                <button class="modal-close" onclick="closeCategoryModal()">&times;</button>
            </div>
            <form onsubmit="submitCategory(event)">
                <input type="hidden" id="cat-id">
                <div class="modal-group">
                    <label for="cat-name">Category Name *</label>
                    <input type="text" id="cat-name" class="modal-input" placeholder="e.g. Pest Control, Car Wash" required>
                </div>
                <div style="display:grid; grid-template-columns:1fr 1fr; gap:12px;">
                    <div class="modal-group">
                        <label for="cat-icon">Category Icon (Emoji / Symbol) *</label>
                        <input type="text" id="cat-icon" class="modal-input" placeholder="e.g. 🛠️, ⚡, 🪠, 🚗, 🧹, ✂️, 💧" value="🛠️" required>
                    </div>
                    <div class="modal-group" id="cat-status-group" style="display:none;">
                        <label for="cat-status">Status</label>
                        <select id="cat-status" class="modal-input">
                            <option value="1">Active</option>
                            <option value="0">Inactive</option>
                        </select>
                    </div>
                </div>
                <div class="modal-group">
                    <label for="cat-image">Category Image (JPG, PNG, WEBP)</label>
                    <input type="file" id="cat-image" class="modal-input" accept=".jpg,.jpeg,.png,.webp" onchange="previewCategoryImage(this)">
                    <div id="cat-image-preview" style="margin-top:8px;"></div>
                </div>
                <div class="modal-group">
                    <label for="cat-desc">Short Description</label>
                    <textarea id="cat-desc" class="modal-textarea" rows="2" placeholder="Brief details about services under this category"></textarea>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn-cancel" onclick="closeCategoryModal()">Cancel</button>
                    <button type="submit" class="btn-action-primary" id="btn-save-cat">Save Category</button>
                </div>
            </form>
        </div>
    </div>

    <!-- Modal: Edit Notification Template -->
<script>
        async function loadCategories() {
            try {
                const res = await fetch(`${API_URL}?action=admin-list-categories`);
                const result = await res.json();
                if (result.success) {
                    allCategories = result.data.categories || [];
                    document.getElementById('side-count-categories').innerText = allCategories.length;
                    renderCategoriesTable();
                } else {
                    showToast('Failed to load categories: ' + result.message);
                }
            } catch (err) {
                console.error(err);
                showToast('Error loading categories.');
            }
        }

        function renderCategoriesTable() {
            const tbody = document.getElementById('categories-table-body');
            if (allCategories.length === 0) {
                tbody.innerHTML = `<tr><td colspan="7" class="empty-state">No categories found. Click "+ Add New Category" to create one.</td></tr>`;
                return;
            }

            tbody.innerHTML = allCategories.map((cat, index) => {
                const iconDisplay = cat.icon && !cat.icon.startsWith('fa-') ? cat.icon : '🛠️';
                const mediaHtml = cat.image_url
                    ? `<img src="../${escapeHtml(cat.image_url)}" alt="${escapeHtml(cat.name)}" style="width:44px;height:44px;object-fit:cover;border-radius:10px;border:1px solid #e2e8f0;">`
                    : `<span style="font-size: 20px;">${escapeHtml(iconDisplay)}</span>`;
                const createdDate = cat.created_at ? cat.created_at.split(' ')[0] : '-';
                const isActive = Number(cat.status) === 1;
                const statusBadge = isActive
                    ? `<span class="badge active" style="cursor:pointer;" onclick="toggleCategoryStatus(${cat.id})">Active</span>`
                    : `<span class="badge" style="cursor:pointer;background:#fee2e2;color:#b91c1c;" onclick="toggleCategoryStatus(${cat.id})">Inactive</span>`;
                return `
                    <tr>
                        <td><strong>${index + 1}</strong></td>
                        <td>${mediaHtml}</td>
                        <td><strong>${escapeHtml(cat.name)}</strong></td>
                        <td style="color: var(--gray-500);">${escapeHtml(cat.description || '-')}</td>
                        <td>${statusBadge}</td>
                        <td>${createdDate}</td>
                        <td style="white-space:nowrap;">
                            <button class="btn" onclick="openEditCategoryModal(${cat.id})" title="Edit Category" style="margin-right:6px;">✏️ Edit</button>
                            <button class="btn btn-delete" onclick="deleteCategory(${cat.id}, '${escapeHtml(cat.name)}')">🗑️ Delete</button>
                        </td>
                    </tr>
                `;
            }).join('');
        }

        function openAddCategoryModal() {
            document.getElementById('cat-modal-title').innerText = '➕ Add New Service Category';
            document.getElementById('cat-id').value = '';
            document.getElementById('cat-name').value = '';
            document.getElementById('cat-icon').value = '🛠️';
            document.getElementById('cat-desc').value = '';
            document.getElementById('cat-status').value = '1';
            document.getElementById('cat-status-group').style.display = 'none';
            document.getElementById('cat-image-preview').innerHTML = '';
            const imgEl = document.getElementById('cat-image');
            if (imgEl) imgEl.value = '';
            document.getElementById('category-modal').style.display = 'flex';
            document.getElementById('cat-name').focus();
        }

        function openEditCategoryModal(catId) {
            const cat = allCategories.find(c => Number(c.id) === Number(catId));
            if (!cat) return;
            document.getElementById('cat-modal-title').innerText = '✏️ Edit Service Category';
            document.getElementById('cat-id').value = cat.id;
            document.getElementById('cat-name').value = cat.name || '';
            document.getElementById('cat-icon').value = cat.icon || '🛠️';
            document.getElementById('cat-desc').value = cat.description || '';
            document.getElementById('cat-status').value = Number(cat.status) === 1 ? '1' : '0';
            document.getElementById('cat-status-group').style.display = 'block';
            const imgEl = document.getElementById('cat-image');
            if (imgEl) imgEl.value = '';
            document.getElementById('cat-image-preview').innerHTML = cat.image_url
                ? `<img src="../${escapeHtml(cat.image_url)}" style="width:96px;height:72px;object-fit:cover;border-radius:8px;border:1px solid #e2e8f0;">`
                : '';
            document.getElementById('category-modal').style.display = 'flex';
            document.getElementById('cat-name').focus();
        }

        function closeCategoryModal() {
            document.getElementById('category-modal').style.display = 'none';
        }

        function previewCategoryImage(input) {
            const box = document.getElementById('cat-image-preview');
            if (input.files && input.files[0]) {
                const url = URL.createObjectURL(input.files[0]);
                box.innerHTML = `<img src="${url}" style="width:96px;height:72px;object-fit:cover;border-radius:8px;border:1px solid #e2e8f0;">`;
            }
        }

        async function submitCategory(e) {
            e.preventDefault();
            const id = document.getElementById('cat-id').value.trim();
            const name = document.getElementById('cat-name').value.trim();
            const icon = document.getElementById('cat-icon').value.trim() || '🛠️';
            const desc = document.getElementById('cat-desc').value.trim();
            const status = document.getElementById('cat-status').value;
            const imgFile = document.getElementById('cat-image').files[0];

            if (!name) {
                alert('Please enter category name');
                return;
            }

            const btn = document.getElementById('btn-save-cat');
            btn.disabled = true;
            btn.innerText = 'Saving...';

            const fd = new FormData();
            if (id) fd.append('id', id);
            fd.append('name', name);
            fd.append('icon', icon);
            fd.append('description', desc);
            if (id) fd.append('status', status);
            if (imgFile) fd.append('image', imgFile);

            const action = id ? 'admin-update-category' : 'admin-add-category';

            try {
                const res = await fetch(`${API_URL}?action=${action}`, {
                    method: 'POST',
                    body: fd
                });

                const data = await res.json();
                if (data.success) {
                    showToast(id ? `Category "${name}" updated! ✨` : `Category "${name}" added successfully! 🎉`);
                    closeCategoryModal();
                    loadCategories();
                } else {
                    alert('Error: ' + data.message);
                }
            } catch (err) {
                console.error(err);
                alert('Network error while saving category.');
            } finally {
                btn.disabled = false;
                btn.innerText = 'Save Category';
            }
        }

        async function toggleCategoryStatus(id) {
            await fetch(`${API_URL}?action=admin-toggle-category`, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json' },
                body: JSON.stringify({ id })
            });
            loadCategories();
        }

        async function deleteCategory(id, name) {
            if (!confirm(`Are you sure you want to delete category "${name}"?`)) {
                return;
            }

            try {
                const res = await fetch(`${API_URL}?action=admin-delete-category`, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({ id: id })
                });

                const data = await res.json();
                if (data.success) {
                    showToast(`Category "${name}" deleted.`);
                    loadCategories();
                } else {
                    alert('Error: ' + data.message);
                }
            } catch (err) {
                console.error(err);
                alert('Network error deleting category.');
            }
        }

        function formatStatus(status) {
            switch(status) {
                case 'pending_verification':
                case 'pending':
                    return 'L1: Awaiting Interview';
                case 'interview_scheduled':
                    return 'L1: Interview Scheduled';
                case 'under_review':
                    return 'L2: Ready for Admin';
                case 'verified':
                    return 'Verified & Active';
                case 'rejected':
                    return 'Rejected';
                default:
                    return (status || '').replace(/_/g, ' ');
            }
        }

        let allCategories = [];

        loadCategories();
</script>
<?php require __DIR__ . '/includes/footer.php'; ?>
