/* ============================================================
   DEBTORA CZ — API Client (Hetzner/Self-hosted version)
   Replaces: Supabase SDK
   All calls go to /api/* on the same domain
   ============================================================ */

(function () {
  'use strict';

  // ─── Admin token (stored in sessionStorage) ──────────────────
  function getAdminToken() {
    return sessionStorage.getItem('debtora_admin_token');
  }
  function setAdminToken(token) {
    sessionStorage.setItem('debtora_admin_token', token);
  }
  function clearAdminToken() {
    sessionStorage.removeItem('debtora_admin_token');
  }

  // ─── Base fetch helper ───────────────────────────────────────
  async function apiFetch(path, options = {}) {
    const headers = { 'Content-Type': 'application/json', ...(options.headers || {}) };
    const token = getAdminToken();
    if (token) headers['Authorization'] = `Bearer ${token}`;

    const res = await fetch(`/api${path}`, { ...options, headers });
    const data = await res.json().catch(() => ({}));

    if (!res.ok) throw new Error(data.error || `HTTP ${res.status}`);
    return data;
  }

  // ─── Public API ─────────────────────────────────────────────
  window.API = {
    // Listings
    getListings: (params = {}) => {
      const q = new URLSearchParams(params).toString();
      return apiFetch(`/listings${q ? '?' + q : ''}`);
    },
    getListing: (id) => apiFetch(`/listings/${id}`),
    createListing: (formData) => fetch('/api/listings', {
      method: 'POST',
      headers: getAdminToken() ? { 'Authorization': `Bearer ${getAdminToken()}` } : {},
      body: formData, // FormData (multipart) — no Content-Type header
    }).then(r => r.json()),

    // Contact
    sendMessage: (data) => apiFetch('/contact', { method: 'POST', body: JSON.stringify(data) }),

    // User registration
    register: (data) => apiFetch('/users/register', { method: 'POST', body: JSON.stringify(data) }),
  };

  // ─── Admin API ───────────────────────────────────────────────
  window.AdminAPI = {
    login: async (password) => {
      const data = await apiFetch('/admin/login', {
        method: 'POST',
        body: JSON.stringify({ password }),
      });
      if (data.token) setAdminToken(data.token);
      return data;
    },
    logout: () => { clearAdminToken(); window.location.href = '/admin'; },
    isLoggedIn: () => !!getAdminToken(),

    // Stats
    getStats: () => apiFetch('/admin/stats'),

    // Listings
    getAllListings: (status) => apiFetch(`/admin/listings${status ? '?status=' + status : ''}`),
    updateListingStatus: (id, status) => apiFetch(`/admin/listings/${id}`, {
      method: 'PATCH', body: JSON.stringify({ status }),
    }),
    deleteListing: (id) => apiFetch(`/admin/listings/${id}`, { method: 'DELETE' }),

    // Users
    getUsers: () => apiFetch('/admin/users'),
    updateUserKyc: (id, kyc_status) => apiFetch(`/admin/users/${id}`, {
      method: 'PATCH', body: JSON.stringify({ kyc_status }),
    }),

    // Messages
    getMessages: () => apiFetch('/admin/messages'),
    markRead: (id) => apiFetch(`/admin/messages/${id}/read`, { method: 'PATCH' }),
  };
})();
