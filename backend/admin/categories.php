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
                                    <th>ID</th>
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
                <h3>➕ Add New Service Category</h3>
                <button class="modal-close" onclick="closeAddCategoryModal()">&times;</button>
            </div>
            <form onsubmit="submitNewCategory(event)">
                <div class="modal-group">
                    <label for="cat-name">Category Name *</label>
                    <input type="text" id="cat-name" class="modal-input" placeholder="e.g. Pest Control, Car Wash" required>
                </div>
                <div class="modal-group">
                    <label for="cat-icon">Category Icon (Emoji / Symbol) *</label>
                    <input type="text" id="cat-icon" class="modal-input" placeholder="e.g. 🛠️, ⚡, 🪠, 🚗, 🧹, ✂️, 💧" value="🛠️" required>
                </div>
                <div class="modal-group">
                    <label for="cat-desc">Short Description</label>
                    <textarea id="cat-desc" class="modal-textarea" rows="2" placeholder="Brief details about services under this category"></textarea>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn-cancel" onclick="closeAddCategoryModal()">Cancel</button>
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

            tbody.innerHTML = allCategories.map(cat => {
                const iconDisplay = cat.icon && !cat.icon.startsWith('fa-') ? cat.icon : '🛠️';
                const createdDate = cat.created_at ? cat.created_at.split(' ')[0] : '-';
                return `
                    <tr>
                        <td><strong>#${cat.id}</strong></td>
                        <td style="font-size: 20px;">${escapeHtml(iconDisplay)}</td>
                        <td><strong>${escapeHtml(cat.name)}</strong></td>
                        <td style="color: var(--gray-500);">${escapeHtml(cat.description || '-')}</td>
                        <td><span class="badge active">Active</span></td>
                        <td>${createdDate}</td>
                        <td>
                            <button class="btn btn-delete" onclick="deleteCategory(${cat.id}, '${escapeHtml(cat.name)}')">🗑️ Delete</button>
                        </td>
                    </tr>
                `;
            }).join('');
        }

        function openAddCategoryModal() {
            document.getElementById('category-modal').style.display = 'flex';
            document.getElementById('cat-name').value = '';
            document.getElementById('cat-desc').value = '';
            document.getElementById('cat-name').focus();
        }

        function closeAddCategoryModal() {
            document.getElementById('category-modal').style.display = 'none';
        }

        async function submitNewCategory(e) {
            e.preventDefault();
            const name = document.getElementById('cat-name').value.trim();
            const icon = document.getElementById('cat-icon').value.trim() || '🛠️';
            const desc = document.getElementById('cat-desc').value.trim();

            if (!name) {
                alert('Please enter category name');
                return;
            }

            const btn = document.getElementById('btn-save-cat');
            btn.disabled = true;
            btn.innerText = 'Saving...';

            try {
                const res = await fetch(`${API_URL}?action=admin-add-category`, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify({
                        name: name,
                        icon: icon,
                        description: desc
                    })
                });

                const data = await res.json();
                if (data.success) {
                    showToast(`Category "${name}" added successfully! 🎉`);
                    closeAddCategoryModal();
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
