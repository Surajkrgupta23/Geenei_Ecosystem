        </main>
    </div>

    <script>
        document.querySelectorAll('.sidebar .nav-item').forEach(link => {
            link.addEventListener('click', () => {
                if (window.innerWidth <= 900) toggleMobileSidebar(false);
            });
        });

        // Load sidebar badge counts
        (async function loadSidebarCounts() {
            try {
                const [provRes, catRes, tplRes] = await Promise.all([
                    fetch(`${API_URL}?action=admin-list-providers`),
                    fetch(`${API_URL}?action=admin-list-categories`),
                    fetch(`${API_URL}?action=admin-list-notification-templates`)
                ]);
                const [provJson, catJson, tplJson] = await Promise.all([
                    provRes.json().catch(() => null),
                    catRes.json().catch(() => null),
                    tplRes.json().catch(() => null)
                ]);
                if (provJson && provJson.success) {
                    const el = document.getElementById('side-count-providers');
                    const count = Array.isArray(provJson.data?.providers)
                        ? provJson.data.providers.length
                        : (Array.isArray(provJson.data) ? provJson.data.length : null);
                    if (el && count !== null) el.innerText = count;
                }
                if (catJson && catJson.success) {
                    const el = document.getElementById('side-count-categories');
                    const count = Array.isArray(catJson.data?.categories)
                        ? catJson.data.categories.length
                        : (Array.isArray(catJson.data) ? catJson.data.length : null);
                    if (el && count !== null) el.innerText = count;
                }
                if (tplJson && tplJson.success) {
                    const el = document.getElementById('side-count-templates');
                    const count = Array.isArray(tplJson.data?.templates)
                        ? tplJson.data.templates.length
                        : (Array.isArray(tplJson.data) ? tplJson.data.length : null);
                    if (el && count !== null) el.innerText = count;
                }
            } catch (e) {}
        })();
    </script>
</body>
</html>

