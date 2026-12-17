<?php
$activePage = 'settings';
$pageTitle = 'App Settings (Provider & Customer)';
$pageDesc = 'Configure branding, dynamic backgrounds, T&C, and support details for both Provider and Customer apps';
require __DIR__ . '/includes/header.php';
?>
            <div style="display:flex;gap:10px;flex-wrap:wrap;margin-bottom:18px;">
                <button type="button" class="settings-tab-btn active" onclick="switchSettingsTab('provider', this)" style="padding:10px 18px;border-radius:10px;border:1px solid #E2E8F0;background:#FF5E00;color:#fff;font-weight:700;font-size:13.5px;cursor:pointer;">📱 Service Provider App</button>
                <button type="button" class="settings-tab-btn" onclick="switchSettingsTab('customer', this)" style="padding:10px 18px;border-radius:10px;border:1px solid #E2E8F0;background:#fff;color:#64748B;font-weight:700;font-size:13.5px;cursor:pointer;">🛍️ Geenei Customer App</button>
                <button type="button" class="settings-tab-btn" onclick="switchSettingsTab('pacs', this)" style="padding:10px 18px;border-radius:10px;border:1px solid #E2E8F0;background:#fff;color:#64748B;font-weight:700;font-size:13.5px;cursor:pointer;">🏛️ Geenei-PACS App</button>
            </div>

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
                                <input type="text" id="setting-app-name" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" required placeholder="Geenei">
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
                                    <input type="email" id="setting-support-email" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 9px 12px; font-size: 13.5px;" placeholder="support@geenei.in">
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
                                        Original Size Preserved (No Cropping)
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
                                    <label style="display: block; font-size: 11.5px; font-weight: 600; color: #64748B; margin-bottom: 4px;">Upload New Poster (Original Aspect Ratio Preserved)</label>
                                    <input type="file" id="file-login-bg" accept="image/*" onchange="previewSettingFile('login-bg')" style="font-size: 12px;">
                                </div>
                            </div>

                            <!-- 3. Wide Screen Outer Wallpaper -->
                            <div style="border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; background: #FFF;">
                                <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px;">
                                    <label style="font-weight: 700; font-size: 13px; color: #1E293B;">3. Outer Screen Wallpaper</label>
                                    <span style="font-size: 11px; background: #ECFDF5; color: #047857; padding: 3px 8px; border-radius: 6px; font-weight: 700;">
                                        Original Size Preserved (No Cropping)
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
                                    <label style="display: block; font-size: 11.5px; font-weight: 600; color: #64748B; margin-bottom: 4px;">Upload New Wallpaper (Original Aspect Ratio Preserved)</label>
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

            <!-- Customer App Settings Tab -->
            <div id="view-customer-settings" style="display:none;">
                <div class="card" style="max-width: 900px;">
                    <div style="display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 20px;">
                        <div>
                            <h3 style="margin-bottom: 6px; font-size: 19px; color: #1E293B;">🛍️ Geenei Customer App Settings</h3>
                            <p style="font-size: 13.5px; color: #64748B;">
                                Dynamically control Customer Login/Register backgrounds, app tagline, support details, and Terms &amp; Conditions without rebuilding the APK.
                            </p>
                        </div>
                        <span class="badge active" style="font-size: 11px; padding: 4px 10px;">Customer App</span>
                    </div>

                    <form id="customer-settings-form" onsubmit="saveCustomerSettings(event)">
                        <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 16px; margin-bottom: 18px;">
                            <div class="form-group">
                                <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">Customer App Name</label>
                                <input type="text" id="cust-app-name" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="Geenei">
                            </div>
                            <div class="form-group">
                                <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">Login/Register Tagline</label>
                                <input type="text" id="cust-app-tagline" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="आपका विश्वसनीय सेवा साथी • Manpower Service Platform">
                            </div>
                        </div>

                        <div style="background: #F8FAFC; border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; margin-bottom: 18px;">
                            <div style="font-weight: 800; font-size: 14px; color: #0F172A; margin-bottom: 14px;">🎧 Customer Support &amp; Helpline Settings</div>
                            <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 16px;">
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">📞 Toll-Free / Helpline Number</label>
                                    <input type="text" id="cust-support-helpline" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="1800-202-5555">
                                </div>
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">✉️ Support Email Address</label>
                                    <input type="email" id="cust-support-email" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="support@geenei.in">
                                </div>
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">💬 WhatsApp Helpline Number</label>
                                    <input type="text" id="cust-support-whatsapp" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="+919876543210">
                                </div>
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">⏰ Support Working Hours</label>
                                    <input type="text" id="cust-support-hours" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="24x7 ग्राहक सहायता">
                                </div>
                            </div>
                        </div>

                        <div class="form-group" style="margin-bottom: 22px;">
                            <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">📜 Terms &amp; Conditions (Shown on Customer Register)</label>
                            <textarea id="cust-terms-text" rows="5" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 13.5px; line-height: 1.5;" placeholder="Enter Terms & Conditions..."></textarea>
                        </div>

                        <div style="font-weight: 800; font-size: 14px; color: #0F172A; margin-bottom: 12px;">🖼️ Customer App Dynamic Assets (<code>backend/assets/images/</code>)</div>

                        <div style="display: flex; flex-direction: column; gap: 16px; margin-bottom: 24px;">
                            <!-- Customer Logo -->
                            <div style="border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; background: #FFF;">
                                <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px;">
                                    <label style="font-weight: 700; font-size: 13px; color: #1E293B;">1. Customer App Logo</label>
                                    <span style="font-size: 11px; background: #EEF2FF; color: #4338CA; padding: 3px 8px; border-radius: 6px; font-weight: 700;">512 × 512 px</span>
                                </div>
                                <div style="display: flex; gap: 16px; align-items: center; margin-bottom: 10px;">
                                    <img id="preview-cust-logo" src="" style="width: 58px; height: 58px; object-fit: contain; border-radius: 50%; border: 1px solid #CBD5E1; padding: 4px;">
                                    <input type="text" id="cust-logo-url" style="flex: 1; border: 1.5px solid #CBD5E1; border-radius: 8px; padding: 8px 12px; font-size: 12.5px; font-family: monospace;" placeholder="assets/images/app_logo.png">
                                </div>
                                <input type="file" id="file-cust-logo" accept="image/*" onchange="previewSettingFile('cust-logo')" style="font-size: 12px;">
                            </div>

                            <!-- Customer Login BG -->
                            <div style="border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; background: #FFF;">
                                <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px;">
                                    <label style="font-weight: 700; font-size: 13px; color: #1E293B;">2. Customer Login Background</label>
                                    <span style="font-size: 11px; background: #FEF3C7; color: #B45309; padding: 3px 8px; border-radius: 6px; font-weight: 700;">Original Size Preserved</span>
                                </div>
                                <div style="display: flex; gap: 16px; align-items: center; margin-bottom: 10px;">
                                    <img id="preview-cust-login-bg" src="" style="width: 50px; height: 78px; object-fit: cover; border-radius: 8px; border: 1px solid #CBD5E1;">
                                    <input type="text" id="cust-login-bg-url" style="flex: 1; border: 1.5px solid #CBD5E1; border-radius: 8px; padding: 8px 12px; font-size: 12.5px; font-family: monospace;" placeholder="assets/images/customer_login_bg.webp">
                                </div>
                                <input type="file" id="file-cust-login-bg" accept="image/*" onchange="previewSettingFile('cust-login-bg')" style="font-size: 12px;">
                            </div>

                            <!-- Customer Register BG -->
                            <div style="border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; background: #FFF;">
                                <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px;">
                                    <label style="font-weight: 700; font-size: 13px; color: #1E293B;">3. Customer Register Background</label>
                                    <span style="font-size: 11px; background: #ECFDF5; color: #047857; padding: 3px 8px; border-radius: 6px; font-weight: 700;">Original Size Preserved</span>
                                </div>
                                <div style="display: flex; gap: 16px; align-items: center; margin-bottom: 10px;">
                                    <img id="preview-cust-register-bg" src="" style="width: 50px; height: 78px; object-fit: cover; border-radius: 8px; border: 1px solid #CBD5E1;">
                                    <input type="text" id="cust-register-bg-url" style="flex: 1; border: 1.5px solid #CBD5E1; border-radius: 8px; padding: 8px 12px; font-size: 12.5px; font-family: monospace;" placeholder="assets/images/register_bg.webp">
                                </div>
                                <input type="file" id="file-cust-register-bg" accept="image/*" onchange="previewSettingFile('cust-register-bg')" style="font-size: 12px;">
                            </div>
                        </div>

                        <button type="submit" id="btn-save-cust-settings" class="btn-action-primary" style="padding: 12px 28px; font-size: 14px; font-weight: 700; border-radius: 12px;">
                            💾 Save Customer App Settings
                        </button>
                    </form>
                </div>
            </div>

            <!-- PACS App Settings Tab -->
            <div id="view-pacs-settings" style="display:none;">
                <div class="card" style="max-width: 900px;">
                    <div style="display: flex; justify-content: space-between; align-items: flex-start; margin-bottom: 20px;">
                        <div>
                            <h3 style="margin-bottom: 6px; font-size: 19px; color: #1E293B;">🏛️ Geenei-PACS App Settings</h3>
                            <p style="font-size: 13.5px; color: #64748B;">
                                Dynamically control PACS App branding, login background, tagline, and support contact details without rebuilding the APK.
                            </p>
                        </div>
                        <span class="badge active" style="font-size: 11px; padding: 4px 10px;">PACS App</span>
                    </div>

                    <form id="pacs-settings-form" onsubmit="savePacsSettings(event)">
                        <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 16px; margin-bottom: 18px;">
                            <div class="form-group">
                                <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">PACS App Name</label>
                                <input type="text" id="pacs-app-name" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="Geenie-PACS">
                            </div>
                            <div class="form-group">
                                <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">PACS Tagline</label>
                                <input type="text" id="pacs-app-tagline" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="प्राथमिक कृषि ऋण सहकारी समिति">
                            </div>
                        </div>

                        <div style="background: #F8FAFC; border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; margin-bottom: 22px;">
                            <div style="font-weight: 800; font-size: 14px; color: #0F172A; margin-bottom: 14px;">🎧 PACS Support &amp; Helpline Settings</div>
                            <div style="display: grid; grid-template-columns: 1fr 1fr; gap: 16px;">
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">📞 Toll-Free / Helpline Number</label>
                                    <input type="text" id="pacs-support-helpline" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="1800-202-5555">
                                </div>
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">✉️ Support Email Address</label>
                                    <input type="email" id="pacs-support-email" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="support@geenei.in">
                                </div>
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">💬 WhatsApp Helpline Number</label>
                                    <input type="text" id="pacs-support-whatsapp" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="+919876543210">
                                </div>
                                <div class="form-group">
                                    <label style="display: block; font-weight: 700; font-size: 13px; margin-bottom: 8px; color: #334155;">⏰ Support Working Hours</label>
                                    <input type="text" id="pacs-support-hours" class="modal-input" style="width: 100%; border: 1.5px solid #CBD5E1; border-radius: 10px; padding: 10px 14px; font-size: 14px;" placeholder="24x7 पैक्स सहायता">
                                </div>
                            </div>
                        </div>

                        <div style="font-weight: 800; font-size: 14px; color: #0F172A; margin-bottom: 12px;">🖼️ PACS App Dynamic Assets (<code>backend/assets/images/</code>)</div>

                        <div style="display: flex; flex-direction: column; gap: 16px; margin-bottom: 24px;">
                            <div style="border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; background: #FFF;">
                                <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px;">
                                    <label style="font-weight: 700; font-size: 13px; color: #1E293B;">1. PACS App Logo</label>
                                    <span style="font-size: 11px; background: #EEF2FF; color: #4338CA; padding: 3px 8px; border-radius: 6px; font-weight: 700;">512 × 512 px</span>
                                </div>
                                <div style="display: flex; gap: 16px; align-items: center; margin-bottom: 10px;">
                                    <img id="preview-pacs-logo" src="" style="width: 58px; height: 58px; object-fit: contain; border-radius: 50%; border: 1px solid #CBD5E1; padding: 4px;">
                                    <input type="text" id="pacs-logo-url" style="flex: 1; border: 1.5px solid #CBD5E1; border-radius: 8px; padding: 8px 12px; font-size: 12.5px; font-family: monospace;" placeholder="assets/images/pacs_app_logo.png">
                                </div>
                                <input type="file" id="file-pacs-logo" accept="image/*" onchange="previewSettingFile('pacs-logo')" style="font-size: 12px;">
                            </div>

                            <div style="border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; background: #FFF;">
                                <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px;">
                                    <label style="font-weight: 700; font-size: 13px; color: #1E293B;">2. PACS Login Background</label>
                                    <span style="font-size: 11px; background: #FEF3C7; color: #B45309; padding: 3px 8px; border-radius: 6px; font-weight: 700;">Original Size Preserved</span>
                                </div>
                                <div style="display: flex; gap: 16px; align-items: center; margin-bottom: 10px;">
                                    <img id="preview-pacs-login-bg" src="" style="width: 50px; height: 78px; object-fit: cover; border-radius: 8px; border: 1px solid #CBD5E1;">
                                    <input type="text" id="pacs-login-bg-url" style="flex: 1; border: 1.5px solid #CBD5E1; border-radius: 8px; padding: 8px 12px; font-size: 12.5px; font-family: monospace;" placeholder="assets/images/pacs_login_bg.jpg">
                                </div>
                                <input type="file" id="file-pacs-login-bg" accept="image/*" onchange="previewSettingFile('pacs-login-bg')" style="font-size: 12px;">
                            </div>

                            <div style="border: 1.5px solid #E2E8F0; border-radius: 14px; padding: 16px; background: #FFF;">
                                <div style="display: flex; justify-content: space-between; align-items: center; margin-bottom: 10px;">
                                    <label style="font-weight: 700; font-size: 13px; color: #1E293B;">3. PACS Dashboard &amp; Outer Background</label>
                                    <span style="font-size: 11px; background: #ECFDF5; color: #047857; padding: 3px 8px; border-radius: 6px; font-weight: 700;">Original Size Preserved</span>
                                </div>
                                <div style="display: flex; gap: 16px; align-items: center; margin-bottom: 10px;">
                                    <img id="preview-pacs-outer-bg" src="" style="width: 75px; height: 45px; object-fit: cover; border-radius: 6px; border: 1px solid #CBD5E1;">
                                    <input type="text" id="pacs-outer-bg-url" style="flex: 1; border: 1.5px solid #CBD5E1; border-radius: 8px; padding: 8px 12px; font-size: 12.5px; font-family: monospace;" placeholder="assets/images/pacs_outer_bg.jpg">
                                </div>
                                <input type="file" id="file-pacs-outer-bg" accept="image/*" onchange="previewSettingFile('pacs-outer-bg')" style="font-size: 12px;">
                            </div>
                        </div>

                        <button type="submit" id="btn-save-pacs-settings" class="btn-action-primary" style="padding: 12px 28px; font-size: 14px; font-weight: 700; border-radius: 12px;">
                            💾 Save PACS App Settings
                        </button>
                    </form>
                </div>
            </div>
<script>
        function switchSettingsTab(tab, btn) {
            document.querySelectorAll('.settings-tab-btn').forEach(b => {
                b.style.background = '#fff';
                b.style.color = '#64748B';
            });
            btn.style.background = '#FF5E00';
            btn.style.color = '#fff';
            document.getElementById('view-settings').style.display = tab === 'provider' ? 'block' : 'none';
            document.getElementById('view-customer-settings').style.display = tab === 'customer' ? 'block' : 'none';
            document.getElementById('view-pacs-settings').style.display = tab === 'pacs' ? 'block' : 'none';
        }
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

                    // Load Customer & PACS App Settings separately
                    await loadCustomerSettings();
                    await loadPacsSettings();
                }
            } catch (e) {
                console.error(e);
            }
        }

        function resolveSharedAssetUrl(val) {
            if (!val) return '';
            if (val.startsWith('http://') || val.startsWith('https://')) {
                return val.replace('/provider_backend/assets/', '/assets/');
            }
            const clean = val.replace(/^\/+/, '');
            return `../${clean}`;
        }

        async function loadCustomerSettings() {
            try {
                const res = await fetch(`../services_backend/api/index.php?action=app-settings`);
                const json = await res.json();
                if (json.success && json.data) {
                    const d = json.data;
                    document.getElementById('cust-app-name').value = d.customer_app_name || 'Geenei';
                    document.getElementById('cust-app-tagline').value = d.customer_app_tagline || 'आपका विश्वसनीय सेवा साथी • Manpower Service Platform';
                    document.getElementById('cust-support-helpline').value = d.customer_support_helpline || '';
                    document.getElementById('cust-support-email').value = d.customer_support_email || '';
                    document.getElementById('cust-support-whatsapp').value = d.customer_support_whatsapp || '';
                    document.getElementById('cust-support-hours').value = d.customer_support_hours || '';
                    document.getElementById('cust-terms-text').value = d.customer_terms_text || '';

                    const custLogo = (d.customer_app_logo || 'assets/images/app_logo.png').replace(/^https?:\/\/[^/]+\/cp_backend\/provider_backend\//, '');
                    const custLoginBg = (d.customer_login_bg_image || 'assets/images/customer_login_bg.webp').replace(/^https?:\/\/[^/]+\/cp_backend\/provider_backend\//, '');
                    const custRegBg = (d.customer_register_bg_image || 'assets/images/register_bg.webp').replace(/^https?:\/\/[^/]+\/cp_backend\/provider_backend\//, '');

                    document.getElementById('cust-logo-url').value = custLogo;
                    document.getElementById('cust-login-bg-url').value = custLoginBg;
                    document.getElementById('cust-register-bg-url').value = custRegBg;

                    document.getElementById('preview-cust-logo').src = resolveSharedAssetUrl(custLogo) + `?t=${Date.now()}`;
                    document.getElementById('preview-cust-login-bg').src = resolveSharedAssetUrl(custLoginBg) + `?t=${Date.now()}`;
                    document.getElementById('preview-cust-register-bg').src = resolveSharedAssetUrl(custRegBg) + `?t=${Date.now()}`;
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

        async function saveCustomerSettings(e) {
            e.preventDefault();
            const btn = document.getElementById('btn-save-cust-settings');
            btn.disabled = true;
            btn.innerText = 'Saving Customer Settings...';

            try {
                const formData = new FormData();
                formData.append('customer_app_name', document.getElementById('cust-app-name').value.trim());
                formData.append('customer_app_tagline', document.getElementById('cust-app-tagline').value.trim());
                formData.append('customer_support_helpline', document.getElementById('cust-support-helpline').value.trim());
                formData.append('customer_support_email', document.getElementById('cust-support-email').value.trim());
                formData.append('customer_support_whatsapp', document.getElementById('cust-support-whatsapp').value.trim());
                formData.append('customer_support_hours', document.getElementById('cust-support-hours').value.trim());
                formData.append('customer_terms_text', document.getElementById('cust-terms-text').value.trim());

                const cLogo = document.getElementById('cust-logo-url').value.trim();
                const cLogin = document.getElementById('cust-login-bg-url').value.trim();
                const cReg = document.getElementById('cust-register-bg-url').value.trim();
                if (cLogo) formData.append('customer_app_logo', cLogo);
                if (cLogin) formData.append('customer_login_bg_image', cLogin);
                if (cReg) formData.append('customer_register_bg_image', cReg);

                const fLogo = document.getElementById('file-cust-logo').files[0];
                if (fLogo) formData.append('customer_app_logo', fLogo);
                const fLogin = document.getElementById('file-cust-login-bg').files[0];
                if (fLogin) formData.append('customer_login_bg_image', fLogin);
                const fReg = document.getElementById('file-cust-register-bg').files[0];
                if (fReg) formData.append('customer_register_bg_image', fReg);

                const res = await fetch(`../services_backend/api/index.php?action=app-settings`, { method: 'POST', body: formData });
                const json = await res.json();
                if (json.success) {
                    showToast('Customer App Settings saved!');
                    document.getElementById('file-cust-logo').value = '';
                    document.getElementById('file-cust-login-bg').value = '';
                    document.getElementById('file-cust-register-bg').value = '';
                    loadCustomerSettings();
                } else {
                    showToast('Failed: ' + (json.message || 'Error'));
                }
            } catch (err) {
                showToast('Network error: ' + err.message);
            } finally {
                btn.disabled = false;
                btn.innerText = '💾 Save Customer App Settings';
            }
        }

        async function loadPacsSettings() {
            try {
                const res = await fetch(`../pacs-backend/api/index.php?action=app-settings`);
                const json = await res.json();
                if (json.success && json.data) {
                    const d = json.data;
                    document.getElementById('pacs-app-name').value = d.pacs_app_name || 'Geenie-PACS';
                    document.getElementById('pacs-app-tagline').value = d.pacs_app_tagline || 'प्राथमिक कृषि ऋण सहकारी समिति';
                    document.getElementById('pacs-support-helpline').value = d.pacs_support_helpline || '';
                    document.getElementById('pacs-support-email').value = d.pacs_support_email || '';
                    document.getElementById('pacs-support-whatsapp').value = d.pacs_support_whatsapp || '';
                    document.getElementById('pacs-support-hours').value = d.pacs_support_hours || '';

                    const pLogo = d.pacs_app_logo || 'assets/images/pacs_app_logo.png';
                    const pBg = d.pacs_login_bg_image || 'assets/images/pacs_login_bg.jpg';
                    const pOuterBg = d.pacs_outer_bg_image || 'assets/images/pacs_outer_bg.jpg';
                    document.getElementById('pacs-logo-url').value = pLogo;
                    document.getElementById('pacs-login-bg-url').value = pBg;
                    document.getElementById('pacs-outer-bg-url').value = pOuterBg;

                    document.getElementById('preview-pacs-logo').src = resolveSharedAssetUrl(pLogo) + `?t=${Date.now()}`;
                    document.getElementById('preview-pacs-login-bg').src = resolveSharedAssetUrl(pBg) + `?t=${Date.now()}`;
                    document.getElementById('preview-pacs-outer-bg').src = resolveSharedAssetUrl(pOuterBg) + `?t=${Date.now()}`;
                }
            } catch (e) {
                console.error(e);
            }
        }

        async function savePacsSettings(e) {
            e.preventDefault();
            const btn = document.getElementById('btn-save-pacs-settings');
            btn.disabled = true;
            btn.innerText = 'Saving PACS Settings...';

            try {
                const formData = new FormData();
                formData.append('pacs_app_name', document.getElementById('pacs-app-name').value.trim());
                formData.append('pacs_app_tagline', document.getElementById('pacs-app-tagline').value.trim());
                formData.append('pacs_support_helpline', document.getElementById('pacs-support-helpline').value.trim());
                formData.append('pacs_support_email', document.getElementById('pacs-support-email').value.trim());
                formData.append('pacs_support_whatsapp', document.getElementById('pacs-support-whatsapp').value.trim());
                formData.append('pacs_support_hours', document.getElementById('pacs-support-hours').value.trim());

                const pLogo = document.getElementById('pacs-logo-url').value.trim();
                const pBg = document.getElementById('pacs-login-bg-url').value.trim();
                const pOuterBg = document.getElementById('pacs-outer-bg-url').value.trim();
                if (pLogo) formData.append('pacs_app_logo', pLogo);
                if (pBg) formData.append('pacs_login_bg_image', pBg);
                if (pOuterBg) formData.append('pacs_outer_bg_image', pOuterBg);

                const fLogo = document.getElementById('file-pacs-logo').files[0];
                if (fLogo) formData.append('pacs_app_logo', fLogo);
                const fBg = document.getElementById('file-pacs-login-bg').files[0];
                if (fBg) formData.append('pacs_login_bg_image', fBg);
                const fOuterBg = document.getElementById('file-pacs-outer-bg').files[0];
                if (fOuterBg) formData.append('pacs_outer_bg_image', fOuterBg);

                const res = await fetch(`../pacs-backend/api/index.php?action=app-settings`, { method: 'POST', body: formData });
                const json = await res.json();
                if (json.success) {
                    showToast('PACS App Settings saved!');
                    document.getElementById('file-pacs-logo').value = '';
                    document.getElementById('file-pacs-login-bg').value = '';
                    document.getElementById('file-pacs-outer-bg').value = '';
                    loadPacsSettings();
                } else {
                    showToast('Failed: ' + (json.message || 'Error'));
                }
            } catch (err) {
                showToast('Network error: ' + err.message);
            } finally {
                btn.disabled = false;
                btn.innerText = '💾 Save PACS App Settings';
            }
        }

        // ================= PROVIDERS =================
loadAppSettings();
</script>
<?php require __DIR__ . '/includes/footer.php'; ?>
