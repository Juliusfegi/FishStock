const body = document.getElementById("inventory-body");
    const notice = document.getElementById("notice");
    const loginPanel = document.getElementById("login-panel");
    const appContent = document.getElementById("app-content");
    const loginForm = document.getElementById("login-form");
    const productForm = document.getElementById("product-form");
    let products = [];
    let movements = [];
    let suppliers = [];
    let staffUsers = [];
    let replenishmentOrders = [];
    let reportData = null;
    let currentRole = "anonymous";
    let currentUsername = "";
    let attentionOnly = false;
    let sidebarNavigationExpanded = true;

    document.getElementById("today").textContent = new Intl.DateTimeFormat(undefined, {
      weekday: "long", year: "numeric", month: "long", day: "numeric"
    }).format(new Date());

    async function request(url, options) {
      let response;
      try {
        response = await fetch(url, options);
      } catch {
        setConnection(false);
        throw new Error("Cannot reach the FishStock server. Start it in PowerShell, then try again.");
      }
      const result = await response.json();
      if (!response.ok) {
        throw new Error(result.error || result.message || `Request failed (${response.status}).`);
      }
      return result;
    }

    function showError(message) {
      notice.textContent = message;
      notice.classList.remove("success");
      notice.classList.add("visible");
    }

    function showSuccess(message) {
      notice.textContent = message;
      notice.classList.add("visible", "success");
    }

    function setConnection(connected) {
      document.getElementById("connection-label").textContent =
        connected ? "SWI-Prolog connected" : "Prolog service unavailable";
      document.getElementById("connection-dot").classList.toggle("disconnected", !connected);
    }

    function showLogin(message = "") {
      currentRole = "anonymous";
      currentUsername = "";
      setAccountDropdownOpen(false);
      document.title = "Sign in | FishStock";
      appContent.hidden = true;
      loginPanel.hidden = false;
      document.getElementById("account-box").hidden = true;
      const loginError = document.getElementById("login-error");
      if (message) {
        loginError.textContent = message;
        loginError.classList.add("visible");
      } else {
        loginError.classList.remove("visible");
      }
    }

    function setAccountDropdownOpen(open, restoreFocus = false) {
      const dropdown = document.getElementById("account-dropdown");
      const trigger = document.getElementById("account-trigger");
      dropdown.hidden = !open;
      trigger.setAttribute("aria-expanded", String(open));
      if (restoreFocus) trigger.focus();
    }

    function setSidebarNavigationExpanded(expanded) {
      sidebarNavigationExpanded = expanded;
      const mobile = window.matchMedia("(max-width: 700px)").matches;
      appContent.classList.toggle("sidebar-collapsed", !mobile && !expanded);
      appContent.classList.toggle("mobile-sidebar-collapsed", mobile && !expanded);
      const toggle = document.getElementById("sidebar-toggle");
      toggle.setAttribute("aria-expanded", String(expanded));
      toggle.setAttribute("aria-label", expanded ? "Collapse navigation" : "Expand navigation");
      toggle.title = expanded ? "Collapse navigation" : "Expand navigation";
    }

    function renderNavigation(role) {
      const links = role === "admin"
        ? [
            ["Overview", "#dashboard-section", "overview"],
            ["Products", "#admin-panel", "products"],
            ["Inventory", "#inventory-panel", "inventory"],
            ["Stock activity", "#stock-movements-panel", "activity"],
            ["Stock history", "#history-panel", "history"],
            ["Recommendations", "#recommendations-panel", "replenishment"],
            ["Approvals", "#replenishments-panel", "approvals"],
            ["Suppliers", "#suppliers-panel", "suppliers"],
            ["Staff accounts", "#users-panel", "staff"],
            ["Reports", "#reports-panel", "reports"]
          ]
        : [
            ["Overview", "#dashboard-section", "overview"],
            ["Inventory", "#inventory-panel", "inventory"],
            ["Stock in / out", "#stock-movements-panel", "activity"],
            ["Recommendations", "#recommendations-panel", "replenishment"],
            ["Stock history", "#history-panel", "history"]
          ];
      const icons = {
        overview: '<svg viewBox="0 0 24 24" fill="none"><rect x="3.5" y="3.5" width="7" height="7" rx="1.5" stroke="currentColor" stroke-width="1.7"/><rect x="13.5" y="3.5" width="7" height="7" rx="1.5" stroke="currentColor" stroke-width="1.7"/><rect x="3.5" y="13.5" width="7" height="7" rx="1.5" stroke="currentColor" stroke-width="1.7"/><rect x="13.5" y="13.5" width="7" height="7" rx="1.5" stroke="currentColor" stroke-width="1.7"/></svg>',
        products: '<svg viewBox="0 0 24 24" fill="none"><path d="m12 3.5 8 4.2v8.6l-8 4.2-8-4.2V7.7l8-4.2Z" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round"/><path d="m4.5 7.9 7.5 4 7.5-4M12 12v8" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round"/></svg>',
        inventory: '<svg viewBox="0 0 24 24" fill="none"><path d="m12 3.5 8 4.2-8 4.1-8-4.1 8-4.2Z" stroke="currentColor" stroke-width="1.7" stroke-linejoin="round"/><path d="m4 12 8 4.1 8-4.1M4 16.3l8 4.2 8-4.2" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>',
        activity: '<svg viewBox="0 0 24 24" fill="none"><path d="M7.5 7H20m0 0-3.5-3.5M20 7l-3.5 3.5M16.5 17H4m0 0 3.5 3.5M4 17l3.5-3.5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>',
        replenishment: '<svg viewBox="0 0 24 24" fill="none"><path d="M4 5h2l2.1 10.1a1.7 1.7 0 0 0 1.7 1.4h7.1a1.7 1.7 0 0 0 1.7-1.3L20 9H7" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/><circle cx="10.5" cy="20" r="1.3" fill="currentColor"/><circle cx="17.5" cy="20" r="1.3" fill="currentColor"/><path d="M13.5 4v6m-2.5-2.5 2.5 2.5L16 7.5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>',
        approvals: '<svg viewBox="0 0 24 24" fill="none"><path d="m5 12.5 4.2 4.2L19.5 6.5" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"/><circle cx="12" cy="12" r="9" stroke="currentColor" stroke-width="1.7"/></svg>',
        suppliers: '<svg viewBox="0 0 24 24" fill="none"><path d="M3.5 20.5h17M5 20V8l7-4 7 4v12M8.5 10.5h.01M12 10.5h.01M15.5 10.5h.01M8.5 14h.01M12 14h.01M15.5 14h.01M10 20v-3.5h4V20" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>',
        staff: '<svg viewBox="0 0 24 24" fill="none"><circle cx="9" cy="8" r="3.2" stroke="currentColor" stroke-width="1.7"/><path d="M3.5 19a5.5 5.5 0 0 1 11 0M16 5.2a3.1 3.1 0 0 1 0 5.9M17 14a4.8 4.8 0 0 1 3.5 4.6" stroke="currentColor" stroke-width="1.7" stroke-linecap="round"/></svg>',
        reports: '<svg viewBox="0 0 24 24" fill="none"><path d="M4 20V11m5 9V5m5 15v-7m5 7V8m2 12H2" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>',
        history: '<svg viewBox="0 0 24 24" fill="none"><path d="M4 11a8 8 0 1 1 2.3 5.7M4 5v6h6m2-2v4l2.5 1.5" stroke="currentColor" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"/></svg>'
      };
      document.getElementById("workspace-navigation").innerHTML =
        `<span class="workspace-nav-heading">Workspace</span>${links.map(([label, target, icon], index) =>
          `<a class="workspace-nav-link${index === 0 ? " active" : ""}" href="${target}" aria-label="${label}" title="${label}"${index === 0 ? ' aria-current="page"' : ""}><span class="nav-icon" aria-hidden="true">${icons[icon]}</span><span class="nav-label">${label}</span></a>`
        ).join("")}`;
    }

    function activateWorkspaceView(target, returnToTop = true) {
      const selectedSection = document.querySelector(target);
      if (!selectedSection || !selectedSection.matches(".workspace-main > section")) return false;
      if (selectedSection.classList.contains("admin-panel") && currentRole !== "admin") return false;

      document.querySelectorAll(".workspace-main > section").forEach(section => {
        const restricted = section.classList.contains("admin-panel") && currentRole !== "admin";
        section.hidden = restricted || section !== selectedSection;
      });
      document.querySelectorAll(".workspace-nav-link").forEach(link => {
        const active = link.getAttribute("href") === target;
        link.classList.toggle("active", active);
        if (active) link.setAttribute("aria-current", "page");
        else link.removeAttribute("aria-current");
      });
      if (returnToTop) window.scrollTo({ top: 0, behavior: "auto" });
      return true;
    }

    async function showDashboard(role, username = "") {
      currentRole = role;
      currentUsername = username;
      document.title = `${role === "admin" ? "Administrator" : "Staff"} | FishStock`;
      loginPanel.hidden = true;
      appContent.hidden = false;
      document.getElementById("account-box").hidden = false;
      const accountRole = document.getElementById("account-role");
      accountRole.textContent = role === "admin" ? "Administrator" : "Staff";
      accountRole.className = `account-role ${role}`;
      const displayName = username || "Store team";
      const nameParts = displayName.trim().split(/\s+/).filter(Boolean);
      const initials = (nameParts.length > 1
        ? `${nameParts[0][0]}${nameParts[nameParts.length - 1][0]}`
        : displayName.slice(0, 2)).toUpperCase();
      document.getElementById("account-name").textContent = displayName;
      document.getElementById("account-avatar").textContent = initials;
      document.getElementById("account-dropdown-name").textContent = displayName;
      document.getElementById("account-dropdown-avatar").textContent = initials;
      const dropdownRole = document.getElementById("account-dropdown-role");
      dropdownRole.textContent = role === "admin" ? "Administrator" : "Staff";
      dropdownRole.className = `account-dropdown-role ${role}`;
      document.getElementById("sidebar-username").textContent = username || "Store team";
      document.getElementById("sidebar-role").textContent =
        role === "admin" ? "Administrator" : "Inventory staff";
      document.getElementById("sidebar-avatar").textContent = initials;
      renderNavigation(role);
      document.getElementById("access-note").hidden = role !== "user";
      document.getElementById("add-product-shortcut").hidden = role !== "admin";
      document.getElementById("attention-filter-label").textContent =
        role === "admin" ? "Needs attention" : "Items to reorder";
      document.getElementById("dashboard-kicker").textContent =
        role === "admin" ? "ADMINISTRATOR WORKSPACE" : "STAFF WORKSPACE";
      document.getElementById("dashboard-title").textContent =
        role === "admin" ? "Inventory control center" : "Your stock overview";
      document.getElementById("dashboard-description").textContent =
        role === "admin"
          ? "Keep products up to date and plan replenishment with confidence."
          : "Check stock levels and see which supplies may need replenishing.";
      document.getElementById("inventory-description").textContent =
        role === "admin"
          ? "Update stock and manage products; recommendations recalculate automatically."
          : "Live stock levels and rule-based replenishment recommendations.";
      document.getElementById("admin-panel").hidden = role !== "admin";
      document.getElementById("replenishments-panel").hidden = role !== "admin";
      document.getElementById("suppliers-panel").hidden = role !== "admin";
      document.getElementById("users-panel").hidden = role !== "admin";
      document.getElementById("reports-panel").hidden = role !== "admin";
      document.getElementById("actions-heading").hidden = role !== "admin";
      activateWorkspaceView("#dashboard-section", false);
      setSidebarNavigationExpanded(!window.matchMedia("(max-width: 700px)").matches);
      document.getElementById("search").value = "";
      document.getElementById("category").value = "";
      attentionOnly = false;
      syncAttentionFilter();
      await loadInventory();
      await loadMovements();
      if (role === "admin") {
        await loadSuppliers();
        await loadReplenishments();
        await loadStaffUsers();
        await loadReports();
      }
    }

    function render() {
      const query = document.getElementById("search").value.trim().toLowerCase();
      const category = document.getElementById("category").value;
      const needsAttention = products.filter(product => product.status !== "in_stock").length;
      const visible = products.filter(product =>
        (!category || product.category === category) &&
        (!attentionOnly || product.status !== "in_stock") &&
        (!query || `${product.name} ${product.category} ${product.supplier}`.toLowerCase().includes(query))
      );
      document.getElementById("product-count").textContent = products.length;
      document.getElementById("unit-count").textContent = products.reduce((sum, product) => sum + product.stock, 0).toLocaleString();
      document.getElementById("attention-count").textContent = needsAttention;
      document.getElementById("suggested-count").textContent = products.reduce((sum, product) => sum + product.recommended_order, 0).toLocaleString();
      document.getElementById("attention-filter-count").textContent = needsAttention;
      document.getElementById("results-count").textContent =
        `Showing ${visible.length} of ${products.length} ${products.length === 1 ? "product" : "products"}`;
      document.getElementById("clear-filters").hidden =
        !query && !category && !attentionOnly;
      const columnCount = currentRole === "admin" ? 7 : 6;
      body.innerHTML = visible.length ? visible.map(product => `
        <tr>
          <td><div class="item-name">${escapeHtml(product.name)}</div><div class="item-category">${escapeHtml(product.category)}</div></td>
          <td>${escapeHtml(product.supplier)}</td>
          <td>${currentRole === "admin" ? `<form class="stock-cell" data-id="${escapeHtml(product.id)}">
            <input class="stock-input" type="number" min="0" step="1" value="${product.stock}" aria-label="Current stock for ${escapeHtml(product.name)}" required>
            <span class="unit">${escapeHtml(product.unit)}</span>
            <button class="save-button" type="submit">Save</button>
          </form>` : `${product.stock} ${escapeHtml(product.unit)}`}</td>
          <td>${product.reorder_point} ${escapeHtml(product.unit)}</td>
          <td><span class="pill ${product.status}">${escapeHtml(product.status_label)}</span></td>
          <td class="${product.recommended_order ? "recommendation" : ""}">${product.recommended_order ? `${product.recommended_order} ${escapeHtml(product.unit)}` : "—"}</td>
          ${currentRole === "admin" ? `<td><div class="actions-cell">
            <button class="edit-button" type="button" data-edit="${escapeHtml(product.id)}">Edit</button>
            <button class="delete-button" type="button" data-delete="${escapeHtml(product.id)}">Delete</button>
          </div></td>` : ""}
        </tr>`).join("") : `<tr><td class="empty" colspan="${columnCount}">${
          attentionOnly && !query && !category
            ? "Everything is in good shape. No products need attention."
            : "No products match these filters."
        }</td></tr>`;
      body.querySelectorAll("form[data-id]").forEach(form => form.addEventListener("submit", updateStock));
      body.querySelectorAll("button[data-edit]").forEach(button =>
        button.addEventListener("click", () => beginEdit(button.dataset.edit)));
      body.querySelectorAll("button[data-delete]").forEach(button =>
        button.addEventListener("click", () => removeProduct(button.dataset.delete)));
      populateMovementProducts();
      renderRecommendations();
      renderApprovalQueue();
    }

    function populateMovementProducts() {
      document.querySelectorAll(".movement-form select[name='product_id']").forEach(select => {
        const selected = select.value;
        select.innerHTML = '<option value="">Choose a product</option>' +
          products.map(product =>
            `<option value="${escapeHtml(product.id)}">${escapeHtml(product.name)} · ${product.stock} ${escapeHtml(product.unit)} available</option>`
          ).join("");
        select.value = selected;
      });
    }

    function renderRecommendations() {
      const recommended = products.filter(product => product.recommended_order > 0);
      document.getElementById("recommendations-body").innerHTML = recommended.length
        ? recommended.map(product => `
            <tr>
              <td><div class="item-name">${escapeHtml(product.name)}</div><div class="item-category">${escapeHtml(product.category)}</div></td>
              <td>${escapeHtml(product.supplier)}</td>
              <td>${product.stock} ${escapeHtml(product.unit)}</td>
              <td><span class="pill ${product.status}">${escapeHtml(product.status_label)}</span></td>
              <td class="recommendation">${product.recommended_order} ${escapeHtml(product.unit)}</td>
            </tr>`).join("")
        : '<tr><td class="empty" colspan="5">No products currently need replenishment.</td></tr>';
    }

    function renderApprovalQueue() {
      if (currentRole !== "admin") return;
      const approvedIds = new Set(replenishmentOrders
        .filter(order => order.status === "approved")
        .map(order => order.product_id));
      const recommended = products.filter(product => product.recommended_order > 0);
      document.getElementById("approval-body").innerHTML = recommended.length
        ? recommended.map(product => {
            const approved = approvedIds.has(product.id);
            return `<tr>
              <td><div class="item-name">${escapeHtml(product.name)}</div><div class="item-category">${escapeHtml(product.category)}</div></td>
              <td>${escapeHtml(product.supplier)}</td>
              <td>${product.stock} ${escapeHtml(product.unit)}</td>
              <td class="recommendation">${product.recommended_order} ${escapeHtml(product.unit)}</td>
              <td><button class="approve-button" type="button" data-approve="${escapeHtml(product.id)}" ${approved ? "disabled" : ""}>${approved ? "Approved" : "Approve order"}</button></td>
            </tr>`;
          }).join("")
        : '<tr><td class="empty" colspan="5">No products currently need replenishment.</td></tr>';
      document.getElementById("approval-body").querySelectorAll("button[data-approve]").forEach(button =>
        button.addEventListener("click", () => approveReplenishment(button.dataset.approve)));

      document.getElementById("approved-orders-body").innerHTML = replenishmentOrders.length
        ? replenishmentOrders.map(order => `
            <tr>
              <td>${formatDate(order.created_at)}</td>
              <td>${escapeHtml(order.product_name)}</td>
              <td>${escapeHtml(order.supplier)}</td>
              <td>${order.quantity} ${escapeHtml(order.unit)}</td>
              <td>${escapeHtml(order.approved_by)}</td>
              <td><span class="pill in_stock">${escapeHtml(order.status)}</span></td>
            </tr>`).join("")
        : '<tr><td class="empty" colspan="6">No replenishment orders approved yet.</td></tr>';
    }

    function formatDate(timestamp) {
      return timestamp
        ? new Intl.DateTimeFormat(undefined, {
            dateStyle: "medium", timeStyle: "short"
          }).format(new Date(timestamp * 1000))
        : "—";
    }

    function renderHistory() {
      const selectedType = document.getElementById("history-type-filter").value;
      const visible = movements.filter(movement => !selectedType || movement.type === selectedType);
      document.getElementById("history-count").textContent =
        `Showing ${visible.length} of ${movements.length} stock movements`;
      document.getElementById("history-body").innerHTML = visible.length
        ? visible.map(movement => `
            <tr>
              <td>${formatDate(movement.occurred_at)}</td>
              <td><div class="item-name">${escapeHtml(movement.product_name)}</div><div class="item-category">${escapeHtml(movement.product_id)}</div></td>
              <td><span class="movement-type ${escapeHtml(movement.type)}">${formatMovementType(movement.type)}</span></td>
              <td>${movement.type === "stock_out" ? "−" : movement.type === "stock_in" ? "+" : ""}${movement.quantity} ${escapeHtml(movement.unit)}</td>
              <td>${movement.stock_after} ${escapeHtml(movement.unit)}</td>
              <td>${escapeHtml(movement.actor)}</td>
              <td>${escapeHtml(movement.reason || "—")}</td>
            </tr>`).join("")
        : '<tr><td class="empty" colspan="7">No stock movements have been recorded yet.</td></tr>';
    }

    function formatMovementType(type) {
      return ({
        stock_in: "Stock in",
        stock_out: "Stock out",
        stock_adjustment: "Admin adjustment"
      })[type] || escapeHtml(type);
    }

    function syncAttentionFilter() {
      const button = document.getElementById("attention-filter");
      button.setAttribute("aria-pressed", String(attentionOnly));
      button.classList.toggle("active", attentionOnly);
    }

    function escapeHtml(value) {
      return String(value).replace(/[&<>"']/g, character => ({
        "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;"
      })[character]);
    }

    async function loadInventory() {
      try {
        const result = await request("/api/products");
        products = result.products;
        const categories = [...new Set(products.map(product => product.category))].sort();
        const select = document.getElementById("category");
        const selected = select.value;
        select.innerHTML = '<option value="">All categories</option>' +
          categories.map(item => `<option value="${escapeHtml(item)}">${escapeHtml(item)}</option>`).join("");
        select.value = selected;
        notice.classList.remove("visible");
        setConnection(true);
        render();
        return true;
      } catch (error) {
        body.innerHTML = `<tr><td class="empty" colspan="${currentRole === "admin" ? 7 : 6}">Unable to load inventory.</td></tr>`;
        setConnection(false);
        showError(error.message);
        return false;
      }
    }

    async function loadMovements() {
      try {
        const result = await request("/api/stock-movements");
        movements = result.movements;
        renderHistory();
        return true;
      } catch (error) {
        document.getElementById("history-body").innerHTML =
          '<tr><td class="empty" colspan="7">Unable to load stock history.</td></tr>';
        showError(error.message);
        return false;
      }
    }

    async function loadSuppliers() {
      try {
        const result = await request("/api/suppliers");
        suppliers = result.suppliers;
        const select = productForm.elements.namedItem("supplier");
        const selected = select.value;
        select.innerHTML = '<option value="">Choose a supplier</option>' +
          suppliers.map(supplier =>
            `<option value="${escapeHtml(supplier.name)}">${escapeHtml(supplier.name)}</option>`
          ).join("");
        select.value = selected;
        renderSuppliers();
        return true;
      } catch (error) {
        showError(error.message);
        return false;
      }
    }

    function renderSuppliers() {
      document.getElementById("suppliers-body").innerHTML = suppliers.length
        ? suppliers.map(supplier => `
            <tr>
              <td><div class="item-name">${escapeHtml(supplier.name)}</div></td>
              <td>${escapeHtml(supplier.contact_name || "—")}</td>
              <td>${escapeHtml(supplier.email || "—")}</td>
              <td>${escapeHtml(supplier.phone || "—")}</td>
              <td><div class="actions-cell">
                <button class="edit-button" type="button" data-edit-supplier="${escapeHtml(supplier.name)}">Edit</button>
                <button class="delete-button" type="button" data-delete-supplier="${escapeHtml(supplier.name)}">Delete</button>
              </div></td>
            </tr>`).join("")
        : '<tr><td class="empty" colspan="5">No suppliers have been added.</td></tr>';
      document.getElementById("suppliers-body").querySelectorAll("[data-edit-supplier]").forEach(button =>
        button.addEventListener("click", () => beginSupplierEdit(button.dataset.editSupplier)));
      document.getElementById("suppliers-body").querySelectorAll("[data-delete-supplier]").forEach(button =>
        button.addEventListener("click", () => removeSupplier(button.dataset.deleteSupplier)));
    }

    function beginSupplierEdit(name) {
      const supplier = suppliers.find(item => item.name === name);
      if (!supplier) return;
      const form = document.getElementById("supplier-form");
      form.dataset.editName = name;
      for (const field of ["name", "contact_name", "email", "phone"]) {
        form.elements.namedItem(field).value = supplier[field] || "";
      }
      form.elements.namedItem("name").disabled = true;
      document.getElementById("supplier-submit").textContent = "Save supplier";
      document.getElementById("supplier-cancel").hidden = false;
      form.scrollIntoView({ behavior: "smooth", block: "center" });
      form.elements.namedItem("contact_name").focus({ preventScroll: true });
    }

    function resetSupplierForm() {
      const form = document.getElementById("supplier-form");
      form.reset();
      delete form.dataset.editName;
      form.elements.namedItem("name").disabled = false;
      document.getElementById("supplier-submit").textContent = "Add supplier";
      document.getElementById("supplier-cancel").hidden = true;
    }

    async function saveSupplier(event) {
      event.preventDefault();
      const form = event.currentTarget;
      const data = new FormData(form);
      const record = {
        name: form.dataset.editName || data.get("name"),
        contact_name: data.get("contact_name"),
        email: data.get("email"),
        phone: data.get("phone")
      };
      const editing = Boolean(form.dataset.editName);
      const button = document.getElementById("supplier-submit");
      button.disabled = true;
      try {
        await request("/api/suppliers", {
          method: editing ? "PUT" : "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(record)
        });
        resetSupplierForm();
        if (await loadSuppliers()) {
          showSuccess(editing ? "Supplier details updated." : "Supplier added.");
        }
      } catch (error) {
        showError(error.message);
      } finally {
        button.disabled = false;
      }
    }

    async function removeSupplier(name) {
      if (!confirm(`Delete supplier ${name}? Suppliers linked to products cannot be removed.`)) return;
      try {
        await request("/api/suppliers/delete", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ name })
        });
        if (await loadSuppliers()) showSuccess("Supplier removed.");
      } catch (error) {
        showError(error.message);
      }
    }

    async function loadStaffUsers() {
      try {
        const result = await request("/api/users");
        staffUsers = result.users;
        renderStaffUsers();
        return true;
      } catch (error) {
        showError(error.message);
        return false;
      }
    }

    function renderStaffUsers() {
      document.getElementById("users-body").innerHTML = staffUsers.length
        ? staffUsers.map(user => `
            <tr>
              <td><div class="item-name">${escapeHtml(user.username)}</div></td>
              <td>${user.managed ? "Managed staff" : "Environment account"}</td>
              <td>${user.created_at ? formatDate(user.created_at) : "Server configured"}</td>
              <td>${user.managed ? `<div class="actions-cell">
                <button class="edit-button" type="button" data-reset-user="${escapeHtml(user.username)}">Reset password</button>
                <button class="delete-button" type="button" data-delete-user="${escapeHtml(user.username)}">Remove</button>
              </div>` : '<span class="protected-label">Protected</span>'}</td>
            </tr>`).join("")
        : '<tr><td class="empty" colspan="4">No staff accounts are configured.</td></tr>';
      document.getElementById("users-body").querySelectorAll("[data-reset-user]").forEach(button =>
        button.addEventListener("click", () => beginPasswordReset(button.dataset.resetUser)));
      document.getElementById("users-body").querySelectorAll("[data-delete-user]").forEach(button =>
        button.addEventListener("click", () => removeStaffUser(button.dataset.deleteUser)));
    }

    function beginPasswordReset(username) {
      const form = document.getElementById("user-form");
      form.dataset.editUsername = username;
      form.elements.namedItem("username").value = username;
      form.elements.namedItem("username").disabled = true;
      form.elements.namedItem("password").value = "";
      document.getElementById("user-submit").textContent = "Reset password";
      document.getElementById("user-cancel").hidden = false;
      form.scrollIntoView({ behavior: "smooth", block: "center" });
      form.elements.namedItem("password").focus({ preventScroll: true });
    }

    function resetUserForm() {
      const form = document.getElementById("user-form");
      form.reset();
      delete form.dataset.editUsername;
      form.elements.namedItem("username").disabled = false;
      document.getElementById("user-submit").textContent = "Create staff account";
      document.getElementById("user-cancel").hidden = true;
    }

    async function saveStaffUser(event) {
      event.preventDefault();
      const form = event.currentTarget;
      const data = new FormData(form);
      const username = form.dataset.editUsername || data.get("username");
      const editing = Boolean(form.dataset.editUsername);
      const button = document.getElementById("user-submit");
      button.disabled = true;
      try {
        await request("/api/users", {
          method: editing ? "PUT" : "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ username, password: data.get("password") })
        });
        resetUserForm();
        if (await loadStaffUsers()) {
          showSuccess(editing ? "Staff password reset." : "Staff account created.");
        }
      } catch (error) {
        showError(error.message);
      } finally {
        button.disabled = false;
      }
    }

    async function removeStaffUser(username) {
      if (!confirm(`Remove staff account ${username}? They will no longer be able to sign in.`)) return;
      try {
        await request("/api/users/delete", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ username })
        });
        if (await loadStaffUsers()) showSuccess("Staff account removed.");
      } catch (error) {
        showError(error.message);
      }
    }

    async function loadReplenishments() {
      try {
        const result = await request("/api/replenishments");
        replenishmentOrders = result.orders;
        renderApprovalQueue();
        return true;
      } catch (error) {
        showError(error.message);
        return false;
      }
    }

    async function approveReplenishment(productId) {
      const product = products.find(item => item.id === productId);
      if (!product || !confirm(`Approve an order for ${product.recommended_order} ${product.unit} of ${product.name}?`)) return;
      try {
        await request("/api/replenishments/approve", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ product_id: productId, quantity: product.recommended_order })
        });
        const ordersRefreshed = await loadReplenishments();
        const reportsRefreshed = await loadReports();
        if (ordersRefreshed && reportsRefreshed) {
          showSuccess("Replenishment order approved.");
        }
      } catch (error) {
        showError(error.message);
      }
    }

    async function loadReports() {
      try {
        reportData = await request("/api/reports");
        document.getElementById("report-products").textContent = reportData.totals.products.toLocaleString();
        document.getElementById("report-units").textContent =
          reportData.products.reduce((total, product) => total + product.stock, 0).toLocaleString();
        document.getElementById("report-movements").textContent = reportData.totals.movements.toLocaleString();
        document.getElementById("report-approvals").textContent = reportData.totals.approved_orders.toLocaleString();
        return true;
      } catch (error) {
        showError(error.message);
        return false;
      }
    }

    function csvValue(value) {
      return `"${String(value == null ? "" : value).replace(/"/g, '""')}"`;
    }

    function downloadCsv(filename, headers, rows) {
      const csv = [headers, ...rows].map(row => row.map(csvValue).join(",")).join("\r\n");
      const url = URL.createObjectURL(new Blob([csv], { type: "text/csv;charset=utf-8" }));
      const link = document.createElement("a");
      link.href = url;
      link.download = filename;
      link.click();
      URL.revokeObjectURL(url);
    }

    function exportInventoryReport() {
      if (!reportData) return;
      downloadCsv("fishstock-inventory.csv",
        ["Product", "Category", "Supplier", "Stock", "Unit", "Reorder point", "Target stock", "Status", "Suggested order"],
        reportData.products.map(product => [
          product.name, product.category, product.supplier, product.stock, product.unit,
          product.reorder_point, product.target_stock, product.status_label, product.recommended_order
        ]));
    }

    function exportMovementReport() {
      downloadCsv("fishstock-stock-history.csv",
        ["Date", "Product", "Movement", "Quantity", "Unit", "Stock before", "Stock after", "Recorded by", "Note"],
        movements.map(movement => [
          formatDate(movement.occurred_at), movement.product_name, formatMovementType(movement.type),
          movement.quantity, movement.unit, movement.stock_before, movement.stock_after,
          movement.actor, movement.reason
        ]));
    }

    async function submitStockMovement(event) {
      event.preventDefault();
      const form = event.currentTarget;
      const data = new FormData(form);
      const button = form.querySelector("button[type='submit']");
      button.disabled = true;
      try {
        await request("/api/stock-movements", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            product_id: data.get("product_id"),
            type: form.dataset.type,
            quantity: Number(data.get("quantity")),
            reason: data.get("reason")
          })
        });
        form.reset();
        let refreshed = await loadInventory();
        refreshed = (await loadMovements()) && refreshed;
        if (currentRole === "admin") {
          refreshed = (await loadReplenishments()) && refreshed;
          refreshed = (await loadReports()) && refreshed;
        }
        if (refreshed) {
          showSuccess(form.dataset.type === "stock_in" ? "Stock received and inventory updated." : "Stock released and inventory updated.");
        }
      } catch (error) {
        showError(error.message);
      } finally {
        button.disabled = false;
      }
    }

    async function updateStock(event) {
      event.preventDefault();
      const form = event.currentTarget;
      const stock = Number(form.querySelector("input").value);
      const button = form.querySelector("button");
      button.disabled = true;
      try {
        await request("/api/stock", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ id: form.dataset.id, stock })
        });
        let refreshed = await loadInventory();
        refreshed = (await loadMovements()) && refreshed;
        if (currentRole === "admin") {
          refreshed = (await loadReplenishments()) && refreshed;
          refreshed = (await loadReports()) && refreshed;
        }
        if (refreshed) {
          showSuccess("Stock quantity updated.");
        }
      } catch (error) {
        showError(error.message);
        button.disabled = false;
      }
    }

    function beginEdit(id) {
      const product = products.find(item => item.id === id);
      if (!product) return;
      productForm.dataset.editId = id;
      for (const field of ["id", "name", "category", "stock", "reorder_point", "target_stock", "unit", "supplier"]) {
        productForm.elements.namedItem(field).value =
          field === "id" ? product.id : product[field];
      }
      productForm.elements.namedItem("id").disabled = true;
      document.getElementById("product-form-title").textContent = `Edit ${product.name}`;
      document.getElementById("product-submit").textContent = "Save changes";
      document.getElementById("cancel-edit").hidden = false;
      activateWorkspaceView("#admin-panel");
      productForm.elements.namedItem("name").focus({ preventScroll: true });
    }

    function resetProductForm() {
      productForm.reset();
      delete productForm.dataset.editId;
      productForm.elements.namedItem("id").disabled = false;
      document.getElementById("product-form-title").textContent = "Add a product";
      document.getElementById("product-submit").textContent = "Add product";
      document.getElementById("cancel-edit").hidden = true;
    }

    async function saveProduct(event) {
      event.preventDefault();
      const formData = new FormData(productForm);
      const id = productForm.dataset.editId || formData.get("id");
      const record = {
        id,
        name: formData.get("name"),
        category: formData.get("category"),
        stock: Number(formData.get("stock")),
        reorder_point: Number(formData.get("reorder_point")),
        target_stock: Number(formData.get("target_stock")),
        unit: formData.get("unit"),
        supplier: formData.get("supplier")
      };
      if (record.target_stock < record.reorder_point) {
        showError("Target stock must be at least the reorder point.");
        return;
      }
      const editing = Boolean(productForm.dataset.editId);
      const button = document.getElementById("product-submit");
      button.disabled = true;
      try {
        await request("/api/products", {
          method: editing ? "PUT" : "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify(record)
        });
        resetProductForm();
        let refreshed = await loadInventory();
        refreshed = (await loadMovements()) && refreshed;
        if (currentRole === "admin") {
          refreshed = (await loadReplenishments()) && refreshed;
          refreshed = (await loadReports()) && refreshed;
        }
        if (refreshed) {
          showSuccess(editing ? "Product updated." : "Product added.");
        }
      } catch (error) {
        showError(error.message);
      } finally {
        button.disabled = false;
      }
    }

    async function removeProduct(id) {
      const product = products.find(item => item.id === id);
      if (!product || !confirm(`Delete ${product.name} from inventory?`)) return;
      try {
        await request("/api/products/delete", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({ id })
        });
        const inventoryRefreshed = await loadInventory();
        const movementsRefreshed = await loadMovements();
        const replenishmentsRefreshed = await loadReplenishments();
        const reportsRefreshed = await loadReports();
        if (inventoryRefreshed && movementsRefreshed && replenishmentsRefreshed && reportsRefreshed) {
          showSuccess("Product removed.");
        }
      } catch (error) {
        showError(error.message);
      }
    }

    async function signIn(event) {
      event.preventDefault();
      const button = loginForm.querySelector("button");
      const buttonLabel = document.getElementById("login-button-label");
      const formData = new FormData(loginForm);
      button.disabled = true;
      button.classList.add("is-loading");
      button.setAttribute("aria-busy", "true");
      buttonLabel.textContent = "Signing you in...";
      try {
        const result = await request("/api/login", {
          method: "POST",
          headers: { "Content-Type": "application/json" },
          body: JSON.stringify({
            username: formData.get("username"),
            password: formData.get("password")
          })
        });
        loginForm.reset();
        await showDashboard(result.role, result.username || formData.get("username"));
      } catch (error) {
        showLogin(error.message);
      } finally {
        button.disabled = false;
        button.classList.remove("is-loading");
        button.removeAttribute("aria-busy");
        buttonLabel.textContent = "Sign in to FishStock";
      }
    }

    async function signOut() {
      try {
        await request("/api/logout", { method: "POST" });
        resetProductForm();
        showLogin();
      } catch (error) {
        resetProductForm();
        showLogin(`Sign out could not be confirmed: ${error.message}`);
      }
    }

    document.getElementById("search").addEventListener("input", render);
    document.getElementById("category").addEventListener("change", render);
    document.getElementById("history-type-filter").addEventListener("change", renderHistory);
    document.getElementById("attention-filter").addEventListener("click", () => {
      attentionOnly = !attentionOnly;
      syncAttentionFilter();
      render();
    });
    document.getElementById("clear-filters").addEventListener("click", () => {
      document.getElementById("search").value = "";
      document.getElementById("category").value = "";
      attentionOnly = false;
      syncAttentionFilter();
      render();
    });
    document.getElementById("add-product-shortcut").addEventListener("click", () => {
      activateWorkspaceView("#admin-panel");
      productForm.elements.namedItem("id").focus({ preventScroll: true });
    });
    document.getElementById("password-toggle").addEventListener("click", event => {
      const toggle = event.currentTarget;
      const password = document.getElementById("login-password");
      const showing = password.type === "password";
      password.type = showing ? "text" : "password";
      toggle.textContent = showing ? "Hide" : "Show";
      toggle.setAttribute("aria-label", showing ? "Hide password" : "Show password");
      toggle.setAttribute("aria-pressed", String(showing));
    });
    loginForm.addEventListener("submit", signIn);
    productForm.addEventListener("submit", saveProduct);
    document.getElementById("cancel-edit").addEventListener("click", resetProductForm);
    document.getElementById("stock-in-form").addEventListener("submit", submitStockMovement);
    document.getElementById("stock-out-form").addEventListener("submit", submitStockMovement);
    document.getElementById("supplier-form").addEventListener("submit", saveSupplier);
    document.getElementById("supplier-cancel").addEventListener("click", resetSupplierForm);
    document.getElementById("user-form").addEventListener("submit", saveStaffUser);
    document.getElementById("user-cancel").addEventListener("click", resetUserForm);
    document.getElementById("export-history").addEventListener("click", exportMovementReport);
    document.getElementById("export-report-history").addEventListener("click", exportMovementReport);
    document.getElementById("export-inventory").addEventListener("click", exportInventoryReport);
    document.getElementById("workspace-navigation").addEventListener("click", event => {
      const link = event.target.closest("a.workspace-nav-link");
      if (!link) return;
      event.preventDefault();
      if (activateWorkspaceView(link.getAttribute("href")) &&
          window.matchMedia("(max-width: 700px)").matches) {
        setSidebarNavigationExpanded(false);
      }
    });
    document.getElementById("sidebar-toggle").addEventListener("click", () => {
      setSidebarNavigationExpanded(!sidebarNavigationExpanded);
    });
    document.getElementById("account-trigger").addEventListener("click", () => {
      setAccountDropdownOpen(document.getElementById("account-dropdown").hidden);
    });
    document.addEventListener("click", event => {
      if (!document.getElementById("account-box").contains(event.target)) {
        setAccountDropdownOpen(false);
      }
    });
    document.addEventListener("keydown", event => {
      if (event.key === "Escape" && !document.getElementById("account-dropdown").hidden) {
        event.preventDefault();
        setAccountDropdownOpen(false, true);
      }
    });
    document.getElementById("logout-button").addEventListener("click", signOut);
    const sidebarBreakpoint = window.matchMedia("(max-width: 700px)");
    sidebarBreakpoint.addEventListener("change", event => {
      setSidebarNavigationExpanded(!event.matches);
    });
    request("/api/me").then(session => {
      setConnection(true);
      if (session.authenticated) showDashboard(session.role, session.username);
      else showLogin();
    }).catch(error => {
      setConnection(false);
      showLogin(error.message);
    });
