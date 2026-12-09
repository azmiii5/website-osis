// Konfigurasi Supabase OSIS SMKN 1 Katibung (Gratis / Free Tier)
// Terhubung ke project: osis-smkn1-katibung
window.OSIS_SUPABASE_CONFIG = {
  url: "https://iyvvqkxuvdhpurrupnpr.supabase.co",
  anonKey: "sb_publishable_uh_M7kiXk_9gv5-ENZNf8Q_jlswwP5W"
};

window.isOsisSupabaseConfigured = function isOsisSupabaseConfigured() {
  const cfg = window.OSIS_SUPABASE_CONFIG || {};
  const url = String(cfg.url || "").trim();
  const key = String(cfg.anonKey || "").trim();
  return (
    url.startsWith("https://") &&
    !url.includes("YOUR-PROJECT-ID") &&
    key.length > 20 &&
    !key.includes("YOUR_SUPABASE_")
  );
};
