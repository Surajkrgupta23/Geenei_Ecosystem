<?php
$activePage = 'templates';
$pageTitle = 'Notification Templates';
$pageDesc = 'Manage dynamic push and in-app notification templates';
require __DIR__ . '/includes/header.php';
?>
            <div id="view-templates">
                <div class="content-card">
                    <div class="card-header">
                        <div class="card-title">
                            <h3>🔔 Notification Templates (Database Managed)</h3>
                            <p>Manage push and in-app notification messages dynamically in MySQL without modifying application code</p>
                        </div>
                    </div>

                    <div class="table-responsive">
                        <table>
                            <thead>
                                <tr>
                                    <th style="width: 60px;">ID</th>
                                    <th style="width: 180px;">Event / Template Key</th>
                                    <th style="width: 220px;">Notification Title</th>
                                    <th>Message Body</th>
                                    <th style="width: 160px;">Dynamic Placeholders</th>
                                    <th style="width: 90px;">Status</th>
                                    <th style="width: 90px;">Action</th>
                                </tr>
                            </thead>
                            <tbody id="templates-table-body">
                                <tr>
                                    <td colspan="7" class="empty-state">Loading notification templates...</td>
                                </tr>
                            </tbody>
                        </table>
                    </div>
                </div>
            </div>

    <!-- Modal: Edit Notification Template -->
    <div id="template-modal" class="modal-overlay">
        <div class="modal" style="max-width: 620px;">
            <div class="modal-header">
                <h3>✏️ Edit Notification Template</h3>
                <button class="modal-close" onclick="closeEditTemplateModal()">&times;</button>
            </div>
            <form onsubmit="submitEditTemplate(event)">
                <input type="hidden" id="tpl-edit-id">
                <input type="hidden" id="tpl-edit-key">
                <div class="modal-group">
                    <label>Template Event / Name</label>
                    <input type="text" id="tpl-edit-name" class="modal-input" disabled style="background:#f1f5f9; color:#475569; font-weight: 600;">
                </div>
                <div class="modal-group">
                    <label>Available Placeholders</label>
                    <div id="tpl-edit-vars" style="font-size: 13px; font-weight: 600; color: #EA580C; background: #FFF7ED; padding: 8px 12px; border-radius: 8px; border: 1px solid #FED7AA;"></div>
                    <span style="font-size: 11.5px; color: #64748B; margin-top: 4px; display: block;">Placeholders like {name}, {category}, {city}, {reason} are dynamically replaced when sending.</span>
                </div>
                <div class="modal-group">
                    <label for="tpl-edit-title">Notification Title *</label>
                    <input type="text" id="tpl-edit-title" class="modal-input" required placeholder="e.g. 🎉 रजिस्ट्रेशन सफल!">
                </div>
                <div class="modal-group">
                    <label for="tpl-edit-body">Notification Message Body *</label>
                    <textarea id="tpl-edit-body" class="modal-textarea" rows="4" required placeholder="Enter message with placeholders like {name}, {category}"></textarea>
                </div>
                <div class="modal-group" style="display: flex; align-items: center; gap: 10px;">
                    <input type="checkbox" id="tpl-edit-active" style="width: 18px; height: 18px; cursor: pointer;">
                    <label for="tpl-edit-active" style="margin: 0; cursor: pointer; font-weight: 600; color: #1E293B;">Enable this notification (Active)</label>
                </div>
                <div class="modal-footer">
                    <button type="button" class="btn-cancel" onclick="closeEditTemplateModal()">Cancel</button>
                    <button type="submit" class="btn-action-primary" id="btn-save-tpl">Save Template</button>
                </div>
            </form>
        </div>
    </div>

<script>
        let allTemplates = [];

        async function loadNotificationTemplates() {
            try {
                const res = await fetch(`${API_URL}?action=admin-list-notification-templates`);
                const json = await res.json();
                if (json.success && json.data && json.data.templates) {
                    allTemplates = json.data.templates;
                    const badge = document.getElementById('side-count-templates');
                    if (badge) badge.innerText = allTemplates.length;
                    renderTemplatesTable();
                }
            } catch (err) {
                console.error('Failed to load templates:', err);
            }
        }

        function renderTemplatesTable() {
            const tbody = document.getElementById('templates-table-body');
            if (!tbody) return;
            if (allTemplates.length === 0) {
                tbody.innerHTML = '<tr><td colspan="7" class="empty-state">No templates found in database</td></tr>';
                return;
            }

            tbody.innerHTML = allTemplates.map(t => `
                <tr>
                    <td><strong>#${t.id}</strong></td>
                    <td>
                        <strong style="color: #1E293B; font-size: 13.5px;">${escapeHtml(t.name)}</strong>
                        <div style="font-size: 11px; color: #64748B; font-family: monospace; margin-top: 2px;">${escapeHtml(t.template_key)}</div>
                    </td>
                    <td style="font-weight: 600; color: #0F172A; font-size: 13px;">${escapeHtml(t.title)}</td>
                    <td style="font-size: 12.5px; color: #334155; max-width: 300px; line-height: 1.4;">${escapeHtml(t.body)}</td>
                    <td><span style="font-size: 11px; background: #FFF7ED; color: #C2410C; border: 1px solid #FFEDD5; padding: 4px 8px; border-radius: 6px; font-family: monospace; font-weight: 600;">${escapeHtml(t.variables || '')}</span></td>
                    <td>
                        <span class="badge ${t.is_active ? 'badge-verified' : 'badge-rejected'}">
                            ${t.is_active ? 'Active' : 'Disabled'}
                        </span>
                    </td>
                    <td>
                        <button class="btn-action-primary" style="padding: 6px 14px; font-size: 12px; border-radius: 6px;" onclick="openEditTemplateModal(${t.id})">
                            ✏️ Edit
                        </button>
                    </td>
                </tr>
            `).join('');
        }

        function openEditTemplateModal(id) {
            const t = allTemplates.find(x => x.id === id);
            if (!t) return;

            document.getElementById('tpl-edit-id').value = t.id;
            document.getElementById('tpl-edit-key').value = t.template_key;
            document.getElementById('tpl-edit-name').value = `${t.name} (${t.template_key})`;
            document.getElementById('tpl-edit-vars').innerText = t.variables || 'None';
            document.getElementById('tpl-edit-title').value = t.title;
            document.getElementById('tpl-edit-body').value = t.body;
            document.getElementById('tpl-edit-active').checked = !!t.is_active;

            document.getElementById('template-modal').classList.add('active');
        }

        function closeEditTemplateModal() {
            document.getElementById('template-modal').classList.remove('active');
        }

        async function submitEditTemplate(e) {
            e.preventDefault();
            const btn = document.getElementById('btn-save-tpl');
            btn.disabled = true;
            btn.innerText = 'Saving...';

            const payload = {
                id: parseInt(document.getElementById('tpl-edit-id').value),
                template_key: document.getElementById('tpl-edit-key').value,
                title: document.getElementById('tpl-edit-title').value,
                body: document.getElementById('tpl-edit-body').value,
                is_active: document.getElementById('tpl-edit-active').checked ? 1 : 0
            };

            try {
                const res = await fetch(`${API_URL}?action=admin-update-notification-template`, {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json' },
                    body: JSON.stringify(payload)
                });
                const json = await res.json();
                if (json.success) {
                    showToast('Notification template updated successfully!');
                    closeEditTemplateModal();
                    loadNotificationTemplates();
                } else {
                    alert('Error: ' + (json.message || 'Failed to update template'));
                }
            } catch (err) {
                alert('Request failed: ' + err.message);
            } finally {
                btn.disabled = false;
                btn.innerText = 'Save Template';
            }
        }
loadNotificationTemplates();
</script>
<?php require __DIR__ . '/includes/footer.php'; ?>
