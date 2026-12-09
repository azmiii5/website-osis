/* OSIS SMKN 1 Katibung — Admin Dashboard CRUD (Supabase) */
(() => {
  const cfg = window.OSIS_SUPABASE_CONFIG || {};
  const configured = typeof window.isOsisSupabaseConfigured === "function"
    ? window.isOsisSupabaseConfigured()
    : false;

  const configWarning = document.getElementById("configWarning");
  const loginSection = document.getElementById("loginSection");
  const dashboardSection = document.getElementById("dashboardSection");
  const loginForm = document.getElementById("loginForm");
  const loginStatus = document.getElementById("loginStatus");
  const loginBtn = document.getElementById("loginBtn");
  const logoutBtn = document.getElementById("logoutBtn");
  const userBadge = document.getElementById("adminUserBadge");
  const toastEl = document.getElementById("globalToast");

  const SECTION_ORDER = {
    "Pengurus Inti": 0,
    "Seksi Bidang Humas": 1,
    "Seksi Bidang Kerohanian": 2,
    "Seksi Bidang Kedisiplinan": 3,
    "Seksi Bidang Keamanan": 4,
    "Seksi Bidang Kreativitas, Keterampilan dan Kewirausahaan": 5,
    "Seksi Bidang Kualitas Jasmani, Kesehatan dan Gizi": 6,
    "Seksi Bidang Teknologi, Informasi dan Komunikasi (TIK)": 7
  };

  let supabase = null;
  let state = {
    members: [],
    programs: [],
    gallery: [],
    aspirations: []
  };

  function esc(value) {
    return String(value ?? "").replace(/[&<>"']/g, ch => ({
      "&": "&amp;",
      "<": "&lt;",
      ">": "&gt;",
      '"': "&quot;",
      "'": "&#39;"
    })[ch]);
  }

  function showToast(message, isError = false) {
    toastEl.textContent = message;
    toastEl.classList.toggle("error", isError);
    toastEl.hidden = false;
    clearTimeout(showToast._timer);
    showToast._timer = setTimeout(() => {
      toastEl.hidden = true;
    }, 4000);
  }

  if (!configured) {
    configWarning.hidden = false;
    loginBtn.disabled = true;
    loginStatus.textContent = "Isi supabase-config.js terlebih dahulu agar fitur login aktif.";
    return;
  }

  if (!window.supabase || typeof window.supabase.createClient !== "function") {
    loginStatus.textContent = "SDK Supabase gagal dimuat. Pastikan perangkat terhubung ke internet.";
    loginStatus.classList.add("error");
    return;
  }

  supabase = window.supabase.createClient(cfg.url, cfg.anonKey);

  async function uploadToStorage(file, folder) {
    if (!file) return null;
    const ext = (file.name.split(".").pop() || "jpg").toLowerCase().replace(/[^a-z0-9]/g, "");
    const safeName = `${Date.now()}-${Math.random().toString(36).slice(2, 8)}.${ext}`;
    const filePath = `${folder}/${safeName}`;

    const { error } = await supabase.storage
      .from("osis-media")
      .upload(filePath, file, { cacheControl: "3600", upsert: false });

    if (error) throw new Error(`Upload gagal: ${error.message}`);

    const { data } = supabase.storage.from("osis-media").getPublicUrl(filePath);
    return data.publicUrl;
  }

  async function verifyStaffRole(user) {
    const { data, error } = await supabase
      .from("profiles")
      .select("role, full_name")
      .eq("id", user.id)
      .maybeSingle();

    if (error) throw new Error(error.message);
    if (!data || !["admin", "editor"].includes(data.role)) {
      await supabase.auth.signOut();
      throw new Error(
        "Akun belum memiliki role 'admin' atau 'editor' di tabel profiles. Jalankan SQL insert profiles sesuai README.md."
      );
    }
    return data;
  }

  function setLoggedInUI(user, profile) {
    loginSection.hidden = true;
    dashboardSection.hidden = false;
    logoutBtn.hidden = false;
    userBadge.hidden = false;
    userBadge.textContent = `${profile.full_name || user.email} (${profile.role.toUpperCase()})`;
  }

  function setLoggedOutUI() {
    loginSection.hidden = false;
    dashboardSection.hidden = true;
    logoutBtn.hidden = true;
    userBadge.hidden = true;
  }

  // Tabs
  document.querySelectorAll(".tab-btn").forEach(btn => {
    btn.addEventListener("click", () => {
      const target = btn.dataset.tab;
      document.querySelectorAll(".tab-btn").forEach(b => b.classList.toggle("active", b === btn));
      document.querySelectorAll(".tab-panel").forEach(p => {
        p.hidden = p.dataset.panel !== target;
      });
    });
  });

  function updateStats() {
    document.getElementById("statMembers").textContent = state.members.length;
    document.getElementById("statPrograms").textContent = state.programs.length;
    document.getElementById("statGallery").textContent = state.gallery.length;
    document.getElementById("statAspirations").textContent = state.aspirations.length;
  }

  // -------------------- MEMBERS --------------------
  function renderMembers() {
    const filterSelect = document.getElementById("memberFilterSection");
    const currentFilter = filterSelect.value;
    const sections = [...new Set(state.members.map(m => m.section))];
    filterSelect.innerHTML = `<option value="ALL">Semua Seksi (${state.members.length})</option>` +
      sections.map(s => `<option value="${esc(s)}">${esc(s)}</option>`).join("");
    if (sections.includes(currentFilter)) filterSelect.value = currentFilter;

    const list = document.getElementById("membersList");
    const rows = filterSelect.value === "ALL"
      ? state.members
      : state.members.filter(m => m.section === filterSelect.value);

    if (!rows.length) {
      list.innerHTML = `<p class="muted-note">Belum ada data pengurus.</p>`;
      return;
    }

    list.innerHTML = rows.map(item => `
      <div class="data-item">
        ${item.photo_url ? `<img class="thumb-mini" src="${esc(item.photo_url)}" alt="">` : ""}
        <div class="data-item-main">
          <h3>${esc(item.name)}</h3>
          <div class="data-item-meta">
            <span class="pill ${item.is_published ? "pub" : "draft"}">${item.is_published ? "PUBLIK" : "DRAFT"}</span>
            <strong>${esc(item.role)}</strong> • ${esc(item.class_name)}<br>
            ${esc(item.section)}
          </div>
        </div>
        <div class="data-item-actions">
          <button type="button" class="btn btn-outline-dark btn-sm" data-edit-member="${item.id}">Edit</button>
          <button type="button" class="btn btn-danger btn-sm" data-del-member="${item.id}">Hapus</button>
        </div>
      </div>
    `).join("");
  }

  document.getElementById("memberFilterSection").addEventListener("change", renderMembers);

  function resetMemberForm() {
    document.getElementById("memberForm").reset();
    document.getElementById("memberId").value = "";
    document.getElementById("memberFormTitle").textContent = "Tambah Pengurus";
    document.getElementById("memberCancel").hidden = true;
    document.getElementById("memberPublished").checked = true;
  }
  document.getElementById("memberCancel").addEventListener("click", resetMemberForm);

  document.getElementById("memberForm").addEventListener("submit", async e => {
    e.preventDefault();
    try {
      const id = document.getElementById("memberId").value;
      const section = document.getElementById("memberSection").value;
      const file = document.getElementById("memberPhotoFile").files[0];
      let photoUrl = document.getElementById("memberPhotoUrl").value.trim() || null;
      if (file) photoUrl = await uploadToStorage(file, "members");

      const payload = {
        name: document.getElementById("memberName").value.trim(),
        role: document.getElementById("memberRole").value.trim(),
        class_name: document.getElementById("memberClass").value.trim(),
        section,
        section_order: SECTION_ORDER[section] ?? 99,
        sort_order: Number(document.getElementById("memberOrder").value || 0),
        photo_url: photoUrl,
        is_published: document.getElementById("memberPublished").checked
      };

      const res = id
        ? await supabase.from("members").update(payload).eq("id", id)
        : await supabase.from("members").insert(payload);

      if (res.error) throw res.error;
      resetMemberForm();
      await loadAllData();
      showToast("Data pengurus berhasil disimpan.");
    } catch (err) {
      showToast(err.message, true);
    }
  });

  document.getElementById("membersList").addEventListener("click", async e => {
    const editId = e.target.dataset.editMember;
    const delId = e.target.dataset.delMember;
    if (editId) {
      const item = state.members.find(m => m.id === editId);
      if (!item) return;
      document.getElementById("memberId").value = item.id;
      document.getElementById("memberName").value = item.name;
      document.getElementById("memberRole").value = item.role;
      document.getElementById("memberClass").value = item.class_name;
      document.getElementById("memberSection").value = item.section;
      document.getElementById("memberOrder").value = item.sort_order;
      document.getElementById("memberPhotoUrl").value = item.photo_url || "";
      document.getElementById("memberPublished").checked = Boolean(item.is_published);
      document.getElementById("memberFormTitle").textContent = "Edit Pengurus";
      document.getElementById("memberCancel").hidden = false;
      window.scrollTo({ top: 0, behavior: "smooth" });
    } else if (delId && confirm("Hapus pengurus ini dari database?")) {
      const { error } = await supabase.from("members").delete().eq("id", delId);
      if (error) return showToast(error.message, true);
      await loadAllData();
      showToast("Pengurus dihapus.");
    }
  });

  // -------------------- PROGRAMS --------------------
  function renderPrograms() {
    const list = document.getElementById("programsList");
    if (!state.programs.length) {
      list.innerHTML = `<p class="muted-note">Belum ada program kerja.</p>`;
      return;
    }
    list.innerHTML = state.programs.map(item => `
      <div class="data-item">
        <div class="data-item-main">
          <h3>${esc(item.icon || "◎")} ${esc(item.title)}</h3>
          <div class="data-item-meta">
            <span class="pill ${item.is_published ? "pub" : "draft"}">${item.is_published ? "PUBLIK" : "DRAFT"}</span>
            <span class="pill">${esc(item.category.toUpperCase())}</span>
            ${esc(item.description)}
          </div>
        </div>
        <div class="data-item-actions">
          <button type="button" class="btn btn-outline-dark btn-sm" data-edit-program="${item.id}">Edit</button>
          <button type="button" class="btn btn-danger btn-sm" data-del-program="${item.id}">Hapus</button>
        </div>
      </div>
    `).join("");
  }

  function resetProgramForm() {
    document.getElementById("programForm").reset();
    document.getElementById("programId").value = "";
    document.getElementById("programFormTitle").textContent = "Tambah Program Kerja";
    document.getElementById("programCancel").hidden = true;
    document.getElementById("programPublished").checked = true;
  }
  document.getElementById("programCancel").addEventListener("click", resetProgramForm);

  document.getElementById("programForm").addEventListener("submit", async e => {
    e.preventDefault();
    try {
      const id = document.getElementById("programId").value;
      const payload = {
        code: document.getElementById("programCode").value.trim() || null,
        icon: document.getElementById("programIcon").value.trim() || "◎",
        title: document.getElementById("programTitle").value.trim(),
        subtitle: document.getElementById("programSubtitle").value.trim() || null,
        category: document.getElementById("programCategory").value,
        sort_order: Number(document.getElementById("programOrder").value || 0),
        description: document.getElementById("programDesc").value.trim(),
        is_published: document.getElementById("programPublished").checked
      };
      const res = id
        ? await supabase.from("programs").update(payload).eq("id", id)
        : await supabase.from("programs").insert(payload);
      if (res.error) throw res.error;
      resetProgramForm();
      await loadAllData();
      showToast("Program kerja berhasil disimpan.");
    } catch (err) {
      showToast(err.message, true);
    }
  });

  document.getElementById("programsList").addEventListener("click", async e => {
    const editId = e.target.dataset.editProgram;
    const delId = e.target.dataset.delProgram;
    if (editId) {
      const item = state.programs.find(p => p.id === editId);
      if (!item) return;
      document.getElementById("programId").value = item.id;
      document.getElementById("programCode").value = item.code || "";
      document.getElementById("programIcon").value = item.icon || "◎";
      document.getElementById("programTitle").value = item.title;
      document.getElementById("programSubtitle").value = item.subtitle || "";
      document.getElementById("programCategory").value = item.category;
      document.getElementById("programOrder").value = item.sort_order;
      document.getElementById("programDesc").value = item.description;
      document.getElementById("programPublished").checked = Boolean(item.is_published);
      document.getElementById("programFormTitle").textContent = "Edit Program Kerja";
      document.getElementById("programCancel").hidden = false;
    } else if (delId && confirm("Hapus program kerja ini?")) {
      const { error } = await supabase.from("programs").delete().eq("id", delId);
      if (error) return showToast(error.message, true);
      await loadAllData();
      showToast("Program kerja dihapus.");
    }
  });

  // -------------------- GALLERY --------------------
  function renderGallery() {
    const list = document.getElementById("galleryList");
    if (!state.gallery.length) {
      list.innerHTML = `<p class="muted-note">Belum ada dokumentasi galeri.</p>`;
      return;
    }
    list.innerHTML = state.gallery.map(item => `
      <div class="data-item">
        ${item.image_url ? `<img class="thumb-mini" src="${esc(item.image_url)}" alt="">` : ""}
        <div class="data-item-main">
          <h3>${esc(item.title)}</h3>
          <div class="data-item-meta">
            <span class="pill ${item.is_published ? "pub" : "draft"}">${item.is_published ? "PUBLIK" : "DRAFT"}</span>
            <span class="pill">${esc(item.category)}</span>
            ${item.is_featured ? `<span class="pill">UTAMA</span>` : ""}
            ${esc(item.caption || "")}
          </div>
        </div>
        <div class="data-item-actions">
          <button type="button" class="btn btn-outline-dark btn-sm" data-edit-gallery="${item.id}">Edit</button>
          <button type="button" class="btn btn-danger btn-sm" data-del-gallery="${item.id}">Hapus</button>
        </div>
      </div>
    `).join("");
  }

  function resetGalleryForm() {
    document.getElementById("galleryForm").reset();
    document.getElementById("galleryId").value = "";
    document.getElementById("galleryFormTitle").textContent = "Tambah Foto Galeri";
    document.getElementById("galleryCancel").hidden = true;
    document.getElementById("galleryPublished").checked = true;
  }
  document.getElementById("galleryCancel").addEventListener("click", resetGalleryForm);

  document.getElementById("galleryForm").addEventListener("submit", async e => {
    e.preventDefault();
    try {
      const id = document.getElementById("galleryId").value;
      const file = document.getElementById("galleryImageFile").files[0];
      let imageUrl = document.getElementById("galleryImageUrl").value.trim();
      if (file) imageUrl = await uploadToStorage(file, "gallery");
      if (!imageUrl) throw new Error("Masukkan URL gambar atau upload file gambar.");

      const payload = {
        title: document.getElementById("galleryTitle").value.trim(),
        category: document.getElementById("galleryCategory").value.trim() || "KEGIATAN",
        sort_order: Number(document.getElementById("galleryOrder").value || 0),
        caption: document.getElementById("galleryCaption").value.trim() || null,
        image_url: imageUrl,
        is_featured: document.getElementById("galleryFeatured").checked,
        is_published: document.getElementById("galleryPublished").checked
      };
      const res = id
        ? await supabase.from("gallery").update(payload).eq("id", id)
        : await supabase.from("gallery").insert(payload);
      if (res.error) throw res.error;
      resetGalleryForm();
      await loadAllData();
      showToast("Foto galeri berhasil disimpan.");
    } catch (err) {
      showToast(err.message, true);
    }
  });

  document.getElementById("galleryList").addEventListener("click", async e => {
    const editId = e.target.dataset.editGallery;
    const delId = e.target.dataset.delGallery;
    if (editId) {
      const item = state.gallery.find(g => g.id === editId);
      if (!item) return;
      document.getElementById("galleryId").value = item.id;
      document.getElementById("galleryTitle").value = item.title;
      document.getElementById("galleryCategory").value = item.category;
      document.getElementById("galleryOrder").value = item.sort_order;
      document.getElementById("galleryCaption").value = item.caption || "";
      document.getElementById("galleryImageUrl").value = item.image_url;
      document.getElementById("galleryFeatured").checked = Boolean(item.is_featured);
      document.getElementById("galleryPublished").checked = Boolean(item.is_published);
      document.getElementById("galleryFormTitle").textContent = "Edit Foto Galeri";
      document.getElementById("galleryCancel").hidden = false;
    } else if (delId && confirm("Hapus foto galeri ini?")) {
      const { error } = await supabase.from("gallery").delete().eq("id", delId);
      if (error) return showToast(error.message, true);
      await loadAllData();
      showToast("Foto galeri dihapus.");
    }
  });

  // -------------------- ASPIRATIONS --------------------
  function renderAspirations() {
    const list = document.getElementById("aspirationsList");
    if (!state.aspirations.length) {
      list.innerHTML = `<p class="muted-note">Belum ada aspirasi masuk dari siswa.</p>`;
      return;
    }
    list.innerHTML = state.aspirations.map(item => `
      <div class="data-item">
        <div class="data-item-main">
          <h3>${esc(item.sender_name)} ${item.sender_class ? `(${esc(item.sender_class)})` : ""}</h3>
          <div class="data-item-meta">
            <span class="pill">${esc(item.category)}</span>
            <span class="pill">${esc(item.status.toUpperCase())}</span>
            ${item.sender_email ? `• ${esc(item.sender_email)}` : ""}<br>
            ${esc(item.message)}
          </div>
        </div>
        <div class="data-item-actions">
          <select data-status-asp="${item.id}">
            <option value="baru" ${item.status === "baru" ? "selected" : ""}>Baru</option>
            <option value="ditinjau" ${item.status === "ditinjau" ? "selected" : ""}>Ditinjau</option>
            <option value="selesai" ${item.status === "selesai" ? "selected" : ""}>Selesai</option>
          </select>
          <button type="button" class="btn btn-danger btn-sm" data-del-asp="${item.id}">Hapus</button>
        </div>
      </div>
    `).join("");
  }

  document.getElementById("refreshAspirations").addEventListener("click", loadAllData);

  document.getElementById("aspirationsList").addEventListener("change", async e => {
    const id = e.target.dataset.statusAsp;
    if (!id) return;
    const { error } = await supabase.from("aspirations").update({ status: e.target.value }).eq("id", id);
    if (error) return showToast(error.message, true);
    showToast("Status aspirasi diperbarui.");
  });

  document.getElementById("aspirationsList").addEventListener("click", async e => {
    const delId = e.target.dataset.delAsp;
    if (delId && confirm("Hapus aspirasi ini?")) {
      const { error } = await supabase.from("aspirations").delete().eq("id", delId);
      if (error) return showToast(error.message, true);
      await loadAllData();
      showToast("Aspirasi dihapus.");
    }
  });

  // -------------------- LOAD & AUTH --------------------
  async function loadAllData() {
    const [membersRes, programsRes, galleryRes, aspRes] = await Promise.all([
      supabase.from("members").select("*").order("section_order").order("sort_order").order("name"),
      supabase.from("programs").select("*").order("sort_order"),
      supabase.from("gallery").select("*").order("sort_order").order("created_at", { ascending: false }),
      supabase.from("aspirations").select("*").order("created_at", { ascending: false })
    ]);

    state.members = membersRes.data || [];
    state.programs = programsRes.data || [];
    state.gallery = galleryRes.data || [];
    state.aspirations = aspRes.data || [];

    updateStats();
    renderMembers();
    renderPrograms();
    renderGallery();
    renderAspirations();
  }

  loginForm.addEventListener("submit", async e => {
    e.preventDefault();
    loginBtn.disabled = true;
    loginStatus.classList.remove("error");
    loginStatus.textContent = "Memeriksa akun...";

    try {
      const email = document.getElementById("loginEmail").value.trim();
      const password = document.getElementById("loginPassword").value;
      const { data, error } = await supabase.auth.signInWithPassword({ email, password });
      if (error) throw error;

      const profile = await verifyStaffRole(data.user);
      setLoggedInUI(data.user, profile);
      await loadAllData();
      loginStatus.textContent = "";
    } catch (err) {
      loginStatus.textContent = err.message;
      loginStatus.classList.add("error");
    } finally {
      loginBtn.disabled = false;
    }
  });

  logoutBtn.addEventListener("click", async () => {
    await supabase.auth.signOut();
    setLoggedOutUI();
  });

  // Auto-restore session
  (async () => {
    const { data } = await supabase.auth.getSession();
    if (!data.session?.user) return;
    try {
      const profile = await verifyStaffRole(data.session.user);
      setLoggedInUI(data.session.user, profile);
      await loadAllData();
    } catch (err) {
      loginStatus.textContent = err.message;
      loginStatus.classList.add("error");
    }
  })();
})();
