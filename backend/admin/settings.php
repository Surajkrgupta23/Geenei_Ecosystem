<?php
$activePage = 'settings';
$pageTitle = 'Service Provider App Settings';
$pageDesc = 'Configure app-wide settings, banners, and support details';
require __DIR__ . '/includes/header.php';
?>
            <div id="view-settings">
                <div class="card" style="max-width: 900px;">
                    <div style="display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 20px;">
                        <div>
                            <h3 style="margin-bottom: 6px; font-size: 19px; color: #1E293B;">📱 Service Provider App Settings</h3>
                            <p style="font-size: 13.5px; color: #64748B;">
                                Manage branding, dynamic support helpline, and full asset paths stored in MySQL database for the Provider App.
                            </p>
                        </div>
                        <span class="badge active" style="font-size: 11px; padding: 4px 10px;">Provider App v2.0</span>
                    </div>

                    <form id="settings-form" onsubmit="saveAppSettings(event)">
                        <!-- App Name & Tagline -->
                        <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 16px; margin-bottom: 20px;">
                            <div class="form-group">
                                <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">Company / App Name</label>
                                <input type="text" id="setting-app-name" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" required placeholder="Cooperative Clap">
                            </div>

                            <div class="form-group">
                                <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">App Tagline / Slogan</label>
                                <input type="text" id="setting-app-tagline" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" required placeholder="आपका विश्वसनीय सेवा साथी">
                            </div>
                        </div>

                        <!-- Dynamic Helpline & Support Info -->
                        <div style="background: #F8FAFC; border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 18px; margin-bottom: 24px;">
                            <div style="font-weight: 800; font-size: 14px; color: #0F172A; margin-bottom: 12px; display: flex; align-items: center; gap: 8px;">
                                <span>🎧</span> Partner Support & Helpline Settings
                            </div>
                            <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 16px; margin-bottom: 14px;">
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 12.5px; margin-bottom: 6px; color: #475569;">📞 Toll-Free / Helpline Number</label>
                                    <input type="text" id="setting-support-helpline" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 9px 12px; font-size: 13.5px;" placeholder="1800-202-5555">
                                </div>
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 12.5px; margin-bottom: 6px; color: #475569;">✉️ Support Email Address</label>
                                    <input type="email" id="setting-support-email" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 9px 12px; font-size: 13.5px;" placeholder="support@cooperativeclap.com">
                                </div>
                            </div>
                            <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 16px;">
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 12.5px; margin-bottom: 6px; color: #475569;">💬 WhatsApp Helpline Number</label>
                                    <input type="text" id="setting-support-whatsapp" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 9px 12px; font-size: 13.5px;" placeholder="+919876543210">
                                </div>
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 12.5px; margin-bottom: 6px; color: #475569;">⏰ Support Working Hours</label>
                                    <input type="text" id="setting-support-hours" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 9px 12px; font-size: 13.5px;" placeholder="24x7 सेवा साथी सहायता">
                                </div>
                            </div>
                        </div>

                        <!-- Brand Images & Full Paths with Auto-Resize to Configured Dimensions -->
                        <div style="font-weight: 800; font-size: 14px; color: #0F172A; margin-bottom: 12px; display: flex; align-items: center; gap: 8px;">
                            <span>🖼️</span> Brand Assets & Full Paths (Auto-Resized on Upload)
                        </div>

                        <div style="display: flex; flex-direction: column; gap: 18px; margin-bottom: 24px;">
                            <!-- 1. App Logo -->
                            <div style="border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; background: #FFF;">
                                <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px;">
                                    <label style="font-weight: 700; font-size: 13px; color: #1E293B;">1. App Logo</label>
                                    <span style="font-size: 11px; background: #EEF2FF; color: #4338CA; padding: 3px 8px; border-radius: 6px; font-weight: 700;">
                                        Configured App Size: 512 × 512 px (Square 1:1)
                                    </span>
                                </div>
                                <div style="display: flex; gap: 16px; align-items: center; margin-bottom: 10px;">
                                    <img id="preview-app-logo" src="" style="width: 60px; height: 60px; object-fit: contain; border-radius: 50%; background: #FFF; border: 1px solid #CBD5E1; padding: 4px; box-shadow: 0 2px 6px rgba(0,0,0,0.06);">
                                    <div style="flex: 1;">
                                        <label style="display: block; font-size: 11.5px; font-weight: 600; color: #64748B; margin-bottom: 4px;">Full DB Path / URL</label>
                                        <input type="text" id="setting-app-logo-url" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 8px; padding: 8px 12px; font-size: 12.5px; font-family: monospace;" placeholder="http://.../assets/images/app_logo.png">
                                    </div>
                                </div>
                                <div>
                                    <label style="display: block; font-size: 11.5px; font-weight: 600; color: #64748B; margin-bottom: 4px;">Upload New Logo (Auto-Resized to 512×512 PNG)</label>
                                    <input type="file" id="file-app-logo" accept="image/*" onchange="previewSettingFile('app-logo')" style="font-size: 12px;">
                                </div>
                            </div>

                            <!-- 2. Login Background Poster -->
                            <div style="border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; background: #FFF;">
                                <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px;">
                                    <label style="font-weight: 700; font-size: 13px; color: #1E293B;">2. Login Background Poster</label>
                                    <span style="font-size: 11px; background: #FEF3C7; color: #B45309; padding: 3px 8px; border-radius: 6px; font-weight: 700;">
                                        Configured App Size: 1080 × 1920 px (Portrait 9:16)
                                    </span>
                                </div>
                                <div style="display: flex; gap: 16px; align-items: center; margin-bottom: 10px;">
                                    <img id="preview-login-bg" src="" style="width: 50px; height: 75px; object-fit: cover; border-radius: 8px; background: #FFF; border: 1px solid #CBD5E1; box-shadow: 0 2px 6px rgba(0,0,0,0.06);">
                                    <div style="flex: 1;">
                                        <label style="display: block; font-size: 11.5px; font-weight: 600; color: #64748B; margin-bottom: 4px;">Full DB Path / URL</label>
                                        <input type="text" id="setting-login-bg-url" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 8px; padding: 8px 12px; font-size: 12.5px; font-family: monospace;" placeholder="http://.../assets/images/login_bg.jpg">
                                    </div>
                                </div>
                                <div>
                                    <label style="display: block; font-size: 11.5px; font-weight: 600; color: #64748B; margin-bottom: 4px;">Upload New Poster (Auto-Resized & Center-Cropped to 1080×1920)</label>
                                    <input type="file" id="file-login-bg" accept="image/*" onchange="previewSettingFile('login-bg')" style="font-size: 12px;">
                                </div>
                            </div>

                            <!-- 3. Wide Screen Outer Wallpaper -->
                            <div style="border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; background: #FFF;">
                                <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px;">
                                    <label style="font-weight: 700; font-size: 13px; color: #1E293B;">3. Outer Screen Wallpaper</label>
                                    <span style="font-size: 11px; background: #ECFDF5; color: #047857; padding: 3px 8px; border-radius: 6px; font-weight: 700;">
                                        Configured App Size: 1920 × 1080 px (Landscape 16:9)
                                    </span>
                                </div>
                                <div style="display: flex; gap: 16px; align-items: center; margin-bottom: 10px;">
                                    <img id="preview-register-bg" src="" style="width: 75px; height: 45px; object-fit: cover; border-radius: 6px; background: #FFF; border: 1px solid #CBD5E1; box-shadow: 0 2px 6px rgba(0,0,0,0.06);">
                                    <div style="flex: 1;">
                                        <label style="display: block; font-size: 11.5px; font-weight: 600; color: #64748B; margin-bottom: 4px;">Full DB Path / URL</label>
                                        <input type="text" id="setting-register-bg-url" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 8px; padding: 8px 12px; font-size: 12.5px; font-family: monospace;" placeholder="http://.../assets/images/register_bg.jpg">
                                    </div>
                                </div>
                                <div>
                                    <label style="display: block; font-size: 11.5px; font-weight: 600; color: #64748B; margin-bottom: 4px;">Upload New Wallpaper (Auto-Resized to 1920×1080)</label>
                                    <input type="file" id="file-register-bg" accept="image/*" onchange="previewSettingFile('register-bg')" style="font-size: 12px;">
                                </div>
                            </div>
                        </div>

                        <button type="submit" id="btn-save-settings" class="btn-action-primary" style="padding: 12px 28px; font-size: 14px; font-weight: 700; border-radius: 12px;">
                            💾 Save Settings to Database
                        </button>
                    </form>
                </div>
            </div>
<script>
        let currentSettings = {};

        async function loadAppSettings() {
            try {
                const res = await fetch(`${API_URL}?action=app_settings`);
                const json = await res.json();
                if (json.success && json.data) {
                    currentSettings = json.data;
                    document.getElementById('setting-app-name').value = json.data.app_name || '';
                    document.getElementById('setting-app-tagline').value = json.data.app_tagline || '';
                    
                    document.getElementById('setting-support-helpline').value = json.data.support_helpline || '';
                    document.getElementById('setting-support-email').value = json.data.support_email || '';
                    document.getElementById('setting-support-whatsapp').value = json.data.support_whatsapp || '';
                    document.getElementById('setting-support-hours').value = json.data.support_hours || '';

                    // Full image URLs / paths directly from DB
                    const logoUrl = json.data.app_logo || '';
                    const loginBgUrl = json.data.login_bg_image || '';
                    const registerBgUrl = json.data.register_bg_image || '';

                    document.getElementById('setting-app-logo-url').value = logoUrl;
                    document.getElementById('setting-login-bg-url').value = loginBgUrl;
                    document.getElementById('setting-register-bg-url').value = registerBgUrl;

                    if (logoUrl) {
                        const resolvedLogo = resolveBackendAssetUrl(logoUrl);
                        document.getElementById('preview-app-logo').src = resolvedLogo.includes('?') ? `${resolvedLogo}&t=${Date.now()}` : `${resolvedLogo}?t=${Date.now()}`;
                    }
                    if (loginBgUrl) {
                        const resolvedLoginBg = resolveBackendAssetUrl(loginBgUrl);
                        document.getElementById('preview-login-bg').src = resolvedLoginBg.includes('?') ? `${resolvedLoginBg}&t=${Date.now()}` : `${resolvedLoginBg}?t=${Date.now()}`;
                    }
                    if (registerBgUrl) {
                        const resolvedRegisterBg = resolveBackendAssetUrl(registerBgUrl);
                        document.getElementById('preview-register-bg').src = resolvedRegisterBg.includes('?') ? `${resolvedRegisterBg}&t=${Date.now()}` : `${resolvedRegisterBg}?t=${Date.now()}`;
                    }
                }
            } catch (e) {
                console.error(e);
            }
        }

        function previewSettingFile(type) {
            const fileInput = document.getElementById(`file-${type}`);
            const preview = document.getElementById(`preview-${type}`);
            if (fileInput.files && fileInput.files[0]) {
                const reader = new FileReader();
                reader.onload = (e) => { preview.src = e.target.result; };
                reader.readAsDataURL(fileInput.files[0]);
            }
        }

        async function saveAppSettings(e) {
            e.preventDefault();
            const btn = document.getElementById('btn-save-settings');
            btn.disabled = true;
            btn.innerText = 'Saving & Resizing Assets...';

            try {
                const formData = new FormData();
                formData.append('app_name', document.getElementById('setting-app-name').value.trim());
                formData.append('app_tagline', document.getElementById('setting-app-tagline').value.trim());
                formData.append('support_helpline', document.getElementById('setting-support-helpline').value.trim());
                formData.append('support_email', document.getElementById('setting-support-email').value.trim());
                formData.append('support_whatsapp', document.getElementById('setting-support-whatsapp').value.trim());
                formData.append('support_hours', document.getElementById('setting-support-hours').value.trim());

                // Send text input full URLs if user typed custom paths
                const customLogo = document.getElementById('setting-app-logo-url').value.trim();
                const customLoginBg = document.getElementById('setting-login-bg-url').value.trim();
                const customRegisterBg = document.getElementById('setting-register-bg-url').value.trim();
                if (customLogo) formData.append('app_logo', customLogo);
                if (customLoginBg) formData.append('login_bg_image', customLoginBg);
                if (customRegisterBg) formData.append('register_bg_image', customRegisterBg);

                // If user selected files, upload them (backend will auto-resize to configured dimensions)
                const logoFile = document.getElementById('file-app-logo').files[0];
                if (logoFile) formData.append('app_logo', logoFile);

                const bgFile = document.getElementById('file-login-bg').files[0];
                if (bgFile) formData.append('login_bg_image', bgFile);

                const regBgFile = document.getElementById('file-register-bg').files[0];
                if (regBgFile) formData.append('register_bg_image', regBgFile);

                const res = await fetch(`${API_URL}?action=app_settings`, {
                    method: 'POST',
                    body: formData
                });
                const json = await res.json();
                if (json.success) {
                    showToast('Settings & Resized Assets successfully saved to database!');
                    // Clear file inputs so they don't re-upload unintentionally
                    document.getElementById('file-app-logo').value = '';
                    document.getElementById('file-login-bg').value = '';
                    document.getElementById('file-register-bg').value = '';
                    loadAppSettings();
                } else {
                    showToast('Failed to update settings: ' + (json.message || 'Error'));
                }
            } catch (err) {
                showToast('Network error: ' + err.message);
            } finally {
                btn.disabled = false;
                btn.innerText = '💾 Save Settings to Database';
            }
        }

        // ================= PROVIDERS =================
loadAppSettings();
</script>
<?php require __DIR__ . '/includes/footer.php'; ?>
