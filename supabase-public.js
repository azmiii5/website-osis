/* OSIS SMKN 1 Katibung — Public Supabase Loader */
(() => {
  const cfg = window.OSIS_SUPABASE_CONFIG || {};
  const configured = typeof window.isOsisSupabaseConfigured === "function"
    ? window.isOsisSupabaseConfigured()
    : false;

  const baseUrl = String(cfg.url || "").replace(/\/+$/, "");
  const anonKey = String(cfg.anonKey || "").trim();

  function escapeHTML(value) {
    return String(value ?? "").replace(/[&<>"']/g, ch => ({
      "&": "&amp;",
      "<": "&lt;",
      ">": "&gt;",
      '"': "&quot;",
      "'": "&#39;"
    })[ch]);
  }

  function safeUrl(value) {
    const raw = String(value || "").trim();
    if (!raw) return "";
    if (/^(https?:\/\/|images\/|assets\/|\.?\/)/i.test(raw)) return raw;
    return "";
  }

  async function supaFetch(table, query) {
    const res = await fetch(`${baseUrl}/rest/v1/${table}?${query}`, {
      headers: {
        apikey: anonKey,
        Authorization: `Bearer ${anonKey}`,
        Accept: "application/json"
      }
    });
    if (!res.ok) {
      throw new Error(`Supabase ${table} error: ${res.status}`);
    }
    return res.json();
  }

  async function supaInsert(table, payload) {
    const res = await fetch(`${baseUrl}/rest/v1/${table}`, {
      method: "POST",
      headers: {
        apikey: anonKey,
        Authorization: `Bearer ${anonKey}`,
        "Content-Type": "application/json",
        Prefer: "return=minimal"
      },
      body: JSON.stringify(payload)
    });
    if (!res.ok) {
      const text = await res.text().catch(() => "");
      throw new Error(text || `Gagal mengirim ke ${table} (${res.status})`);
    }
  }

  function renderMembersFromDB(rows) {
    if (!Array.isArray(rows) || rows.length === 0) return;
    if (typeof window.renderOsisMembersDirectory !== "function") return;

    const sectionMap = new Map();
    rows.forEach(item => {
      const title = item.section || "Pengurus OSIS";
      if (!sectionMap.has(title)) {
        sectionMap.set(title, {
          title,
          sectionOrder: Number(item.section_order ?? 99),
          members: []
        });
      }
      sectionMap.get(title).members.push({
        name: item.name,
        role: item.role,
        className: item.class_name,
        photoUrl: safeUrl(item.photo_url)
      });
    });

    const sections = [...sectionMap.values()].sort((a, b) => a.sectionOrder - b.sectionOrder);
    window.renderOsisMembersDirectory(sections);
  }

  function renderProgramsFromDB(rows) {
    const grid = document.getElementById("programGrid");
    if (!grid || !Array.isArray(rows) || rows.length === 0) return;

    const categories = [...new Set(rows.map(r => String(r.category || "umum").toLowerCase().trim()).filter(Boolean))];
    const filterRow = document.querySelector("#program .filter-row");
    if (filterRow && categories.length > 0) {
      filterRow.innerHTML = [
        `<button class="filter-btn active" data-filter="all">Semua</button>`,
        ...categories.map(cat => {
          const label = cat.charAt(0).toUpperCase() + cat.slice(1);
          return `<button class="filter-btn" data-filter="${escapeHTML(cat)}">${escapeHTML(label)}</button>`;
        })
      ].join("");
    }

    grid.innerHTML = rows.map((item, idx) => {
      const category = String(item.category || "umum").toLowerCase().trim();
      const code = item.code || `PROGRAM ${String(idx + 1).padStart(2, "0")}`;
      const icon = item.icon || "◎";
      const subtitleHtml = item.subtitle
        ? `<strong><em>${escapeHTML(item.subtitle)}</em></strong><br>`
        : "";
      return `
        <article class="program-card reveal is-visible" data-category="${escapeHTML(category)}">
          <div class="program-top"><span>${escapeHTML(code)}</span><span class="program-symbol">↗</span></div>
          <div class="program-icon">${escapeHTML(icon)}</div>
          <h3>${escapeHTML(item.title)}</h3>
          <p>${subtitleHtml}${escapeHTML(item.description)}</p>
          <span class="category-tag">${escapeHTML(category.toUpperCase())}</span>
        </article>
      `;
    }).join("");

    if (typeof window.bindProgramFilters === "function") {
      window.bindProgramFilters();
    }
  }

  function renderGalleryFromDB(rows) {
    const grid = document.getElementById("galleryGrid");
    const note = document.querySelector("#kegiatan .gallery-note");
    if (!grid) return;

    if (!Array.isArray(rows) || rows.length === 0) {
      if (note) {
        note.textContent = "Dokumentasi kegiatan akan muncul otomatis setelah ditambahkan oleh admin melalui dashboard.";
      }
      return;
    }

    grid.innerHTML = rows.map((item, idx) => {
      const imgUrl = safeUrl(item.image_url);
      if (!imgUrl) return "";
      const isLarge = item.is_featured || idx === 0;
      const caption = item.caption || item.title || "";
      return `
        <button type="button" class="gallery-item ${isLarge ? "gallery-large" : ""}" data-image="${escapeHTML(imgUrl)}" data-caption="${escapeHTML(caption)}">
          <img src="${escapeHTML(imgUrl)}" alt="${escapeHTML(item.title || "Dokumentasi OSIS")}" loading="lazy">
          <span class="gallery-plus" aria-hidden="true">+</span>
          <span class="gallery-caption">
            <small>${escapeHTML(String(item.category || "KEGIATAN").toUpperCase())}</small>
            <strong>${escapeHTML(item.title)}</strong>
          </span>
        </button>
      `;
    }).join("");

    if (note) {
      note.textContent = `Menampilkan ${rows.length} dokumentasi resmi kegiatan OSIS SMKN 1 Katibung.`;
    }
  }

  function bindAspirationForm() {
    const form = document.getElementById("contactForm");
    const feedback = document.getElementById("formFeedback");
    if (!form) return;

    form.addEventListener("submit", async event => {
      event.preventDefault();
      if (!form.reportValidity()) return;

      const data = new FormData(form);
      const senderName = String(data.get("name") || "").trim();
      const senderClass = String(data.get("class_name") || "").trim();
      const senderEmail = String(data.get("email") || "").trim();
      const category = String(data.get("category") || "Aspirasi").trim();
      const message = String(data.get("message") || "").trim();

      if (!configured) {
        if (feedback) {
          feedback.textContent = "Database Supabase belum diisi di supabase-config.js. Pesan belum tersimpan ke server.";
        }
        return;
      }

      const submitBtn = form.querySelector('button[type="submit"]');
      if (submitBtn) submitBtn.disabled = true;
      if (feedback) feedback.textContent = "Mengirim aspirasi ke database OSIS...";

      try {
        await supaInsert("aspirations", {
          sender_name: senderName,
          sender_class: senderClass || null,
          sender_email: senderEmail || null,
          category,
          message
        });
        form.reset();
        if (feedback) {
          feedback.textContent = "Terima kasih! Aspirasi kamu berhasil tersimpan di database OSIS.";
          feedback.style.color = "#1b6e42";
        }
      } catch (err) {
        if (feedback) {
          feedback.textContent = `Gagal mengirim aspirasi: ${err.message}`;
          feedback.style.color = "#b42318";
        }
      } finally {
        if (submitBtn) submitBtn.disabled = false;
      }
    });
  }

  async function initPublicDatabase() {
    bindAspirationForm();
    if (!configured) return;

    const results = await Promise.allSettled([
      supaFetch("members", "select=name,role,class_name,section,section_order,sort_order,photo_url&is_published=eq.true&order=section_order.asc,sort_order.asc,name.asc"),
      supaFetch("programs", "select=code,title,subtitle,description,category,icon,sort_order&is_published=eq.true&order=sort_order.asc"),
      supaFetch("gallery", "select=title,category,caption,image_url,is_featured,sort_order&is_published=eq.true&order=sort_order.asc,created_at.desc")
    ]);

    if (results[0].status === "fulfilled") renderMembersFromDB(results[0].value);
    if (results[1].status === "fulfilled") renderProgramsFromDB(results[1].value);
    if (results[2].status === "fulfilled") renderGalleryFromDB(results[2].value);
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", initPublicDatabase);
  } else {
    initPublicDatabase();
  }
})();
