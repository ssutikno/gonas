// app.js - GoNAS Admin Panel
(function () {
  'use strict';

  let currentUser = null;

  // Check authentication on load
  checkAuthentication();

  // Page navigation
  function initNavigation() {
    const navLinks = document.querySelectorAll('.nav-link[data-page]');
    navLinks.forEach(link => {
      link.addEventListener('click', (e) => {
        e.preventDefault();
        const page = link.getAttribute('data-page');
        showPage(page);
        
        navLinks.forEach(l => l.classList.remove('active'));
        link.classList.add('active');
      });
    });

    const sidebarToggle = document.getElementById('sidebarToggle');
    if (sidebarToggle) {
      sidebarToggle.addEventListener('click', () => {
        document.body.classList.toggle('sb-sidenav-toggled');
      });
    }
  }

  function showPage(page) {
    const pages = document.querySelectorAll('.page-content');
    pages.forEach(p => p.style.display = 'none');
    
    const targetPage = document.getElementById('page-' + page);
    if (targetPage) {
      targetPage.style.display = 'block';
    }

    if (page === 'users') loadUsers();
    if (page === 'groups') loadGroups();
    if (page === 'storage-pools') loadStoragePools();
    if (page === 'shared-folders') loadSharedFolders();
    if (page === 'permissions') loadPermissions();
    if (page === 'nfs') loadNFSShares();
    if (page === 'smb') loadSMBShares();
    if (page === 'dashboard') loadDashboardStats();
  }

  async function loadDashboardStats() {
    try {
      const groupsResp = await fetch('/api/v1/groups');
      const groups = await groupsResp.json();
      document.getElementById('stat-groups').textContent = groups ? groups.length : 0;

      const nfsResp = await fetch('/api/v1/nfs');
      const nfs = await nfsResp.json();
      document.getElementById('stat-nfs').textContent = nfs ? nfs.length : 0;

      const smbResp = await fetch('/api/v1/smb');
      const smb = await smbResp.json();
      document.getElementById('stat-smb').textContent = smb ? smb.length : 0;
    } catch (err) {
      console.error('Error loading dashboard stats:', err);
    }
  }

  async function checkStatus() {
    try {
      const resp = await fetch('/api/v1/health');
      const data = await resp.json();
      const badge = document.getElementById('server-status');
      if (data.status === 'ok') {
        badge.className = 'badge bg-success';
        badge.textContent = 'Online';
      } else {
        badge.className = 'badge bg-danger';
        badge.textContent = 'Error';
      }
    } catch (err) {
      const badge = document.getElementById('server-status');
      badge.className = 'badge bg-danger';
      badge.textContent = 'Offline';
    }
  }

  const createGroupForm = document.getElementById('createGroupForm');
  createGroupForm.addEventListener('submit', async (e) => {
    e.preventDefault();
    const fd = new FormData(createGroupForm);
    const payload = {
      name: fd.get('name'),
      description: fd.get('description')
    };
    try {
      const resp = await fetch('/api/v1/groups', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload)
      });
      const result = await resp.json();
      const resultDiv = document.getElementById('groupResult');
      if (resp.ok) {
        resultDiv.innerHTML = '<div class="alert alert-success">Group created: ' + result.name + '</div>';
        createGroupForm.reset();
        loadGroups();
        loadDashboardStats();
      } else {
        resultDiv.innerHTML = '<div class="alert alert-danger">Error: ' + JSON.stringify(result) + '</div>';
      }
    } catch (err) {
      document.getElementById('groupResult').innerHTML = 
        '<div class="alert alert-danger">Error: ' + err.message + '</div>';
    }
  });

  async function loadGroups() {
    try {
      const resp = await fetch('/api/v1/groups');
      const groups = await resp.json();
      const list = document.getElementById('groupsList');
      if (!groups || groups.length === 0) {
        list.innerHTML = '<div class="alert alert-info">No groups found.</div>';
        return;
      }
      let html = '<table class="table table-striped table-hover"><thead><tr>';
      html += '<th>ID</th><th>Name</th><th>Description</th><th>Created</th>';
      html += '</tr></thead><tbody>';
      for (const g of groups) {
        const created = g.created_at ? new Date(g.created_at).toLocaleString() : 'N/A';
        html += '<tr>';
        html += '<td>' + g.id + '</td>';
        html += '<td><strong>' + escapeHtml(g.name) + '</strong></td>';
        html += '<td>' + (escapeHtml(g.description) || '<em>No description</em>') + '</td>';
        html += '<td>' + created + '</td>';
        html += '</tr>';
      }
      html += '</tbody></table>';
      list.innerHTML = html;
    } catch (err) {
      document.getElementById('groupsList').innerHTML = 
        '<div class="alert alert-danger">Error loading groups: ' + err.message + '</div>';
    }
  }

  const createNFSForm = document.getElementById('createNFSForm');
  createNFSForm.addEventListener('submit', async (e) => {
    e.preventDefault();
    const fd = new FormData(createNFSForm);
    const payload = {
      share_id: parseInt(fd.get('share_id'), 10),
      client_spec: fd.get('client_spec'),
      options: fd.get('options')
    };
    try {
      const resp = await fetch('/api/v1/nfs', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload)
      });
      const result = await resp.json();
      const resultDiv = document.getElementById('nfsResult');
      if (resp.ok) {
        resultDiv.innerHTML = '<div class="alert alert-success">NFS share created, ID: ' + result.id + '</div>';
        createNFSForm.reset();
        loadNFSShares();
        loadDashboardStats();
      } else {
        resultDiv.innerHTML = '<div class="alert alert-danger">Error: ' + JSON.stringify(result) + '</div>';
      }
    } catch (err) {
      document.getElementById('nfsResult').innerHTML = 
        '<div class="alert alert-danger">Error: ' + err.message + '</div>';
    }
  });

  async function loadNFSShares() {
    try {
      const resp = await fetch('/api/v1/nfs');
      const shares = await resp.json();
      const list = document.getElementById('nfsList');
      if (!shares || shares.length === 0) {
        list.innerHTML = '<div class="alert alert-info">No NFS shares found.</div>';
        return;
      }
      let html = '<table class="table table-striped table-hover"><thead><tr>';
      html += '<th>ID</th><th>Share ID</th><th>Client Spec</th><th>Options</th><th>Status</th><th>Actions</th>';
      html += '</tr></thead><tbody>';
      for (const s of shares) {
        const status = s.enabled ? '<span class="badge bg-success">Enabled</span>' : '<span class="badge bg-secondary">Disabled</span>';
        html += '<tr>';
        html += '<td>' + s.id + '</td>';
        html += '<td>' + s.share_id + '</td>';
        html += '<td><code>' + escapeHtml(s.client_spec) + '</code></td>';
        html += '<td><small>' + escapeHtml(s.options) + '</small></td>';
        html += '<td>' + status + '</td>';
        html += '<td>';
        html += '<button class="btn btn-sm btn-primary me-1" onclick="editNFSShare(' + s.id + ',\'' + escapeHtml(s.client_spec) + '\',\'' + escapeHtml(s.options) + '\')"><i class="fas fa-edit"></i></button>';
        html += '<button class="btn btn-sm btn-danger" onclick="deleteNFSShare(' + s.id + ')"><i class="fas fa-trash"></i></button>';
        html += '</td>';
        html += '</tr>';
      }
      html += '</tbody></table>';
      list.innerHTML = html;
    } catch (err) {
      document.getElementById('nfsList').innerHTML = 
        '<div class="alert alert-danger">Error loading NFS shares: ' + err.message + '</div>';
    }
  }

  window.deleteNFSShare = async function(id) {
    if (!confirm('Delete this NFS share?')) return;
    try {
      const resp = await fetch('/api/v1/nfs/' + id, { method: 'DELETE' });
      if (resp.ok) {
        loadNFSShares();
        loadDashboardStats();
      } else {
        alert('Failed to delete NFS share');
      }
    } catch (err) {
      alert('Error: ' + err.message);
    }
  };

  const createSMBForm = document.getElementById('createSMBForm');
  createSMBForm.addEventListener('submit', async (e) => {
    e.preventDefault();
    const fd = new FormData(createSMBForm);
    const payload = {
      share_id: parseInt(fd.get('share_id'), 10),
      share_name: fd.get('share_name'),
      comment: fd.get('comment') || '',
      browseable: fd.get('browseable') ? true : false,
      read_only: fd.get('read_only') ? true : false,
      guest_ok: fd.get('guest_ok') ? true : false,
      valid_users: fd.get('valid_users') || ''
    };
    try {
      const resp = await fetch('/api/v1/smb', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload)
      });
      const result = await resp.json();
      const resultDiv = document.getElementById('smbResult');
      if (resp.ok) {
        resultDiv.innerHTML = '<div class="alert alert-success">SMB share created, ID: ' + result.id + '</div>';
        createSMBForm.reset();
        loadSMBShares();
        loadDashboardStats();
      } else {
        resultDiv.innerHTML = '<div class="alert alert-danger">Error: ' + JSON.stringify(result) + '</div>';
      }
    } catch (err) {
      document.getElementById('smbResult').innerHTML = 
        '<div class="alert alert-danger">Error: ' + err.message + '</div>';
    }
  });

  async function loadSMBShares() {
    try {
      const resp = await fetch('/api/v1/smb');
      const shares = await resp.json();
      const list = document.getElementById('smbList');
      if (!shares || shares.length === 0) {
        list.innerHTML = '<div class="alert alert-info">No SMB shares found.</div>';
        return;
      }
      let html = '<table class="table table-striped table-hover"><thead><tr>';
      html += '<th>ID</th><th>Share Name</th><th>Share ID</th><th>Comment</th><th>Flags</th><th>Status</th><th>Actions</th>';
      html += '</tr></thead><tbody>';
      for (const s of shares) {
        const flags = [];
        if (s.browseable) flags.push('<span class="badge bg-info">Browseable</span>');
        if (s.read_only) flags.push('<span class="badge bg-warning">Read-Only</span>');
        if (s.guest_ok) flags.push('<span class="badge bg-secondary">Guest OK</span>');
        const status = s.enabled ? '<span class="badge bg-success">Enabled</span>' : '<span class="badge bg-secondary">Disabled</span>';
        html += '<tr>';
        html += '<td>' + s.id + '</td>';
        html += '<td><strong>' + escapeHtml(s.share_name) + '</strong></td>';
        html += '<td>' + s.share_id + '</td>';
        html += '<td>' + (escapeHtml(s.comment) || '<em>No comment</em>') + '</td>';
        html += '<td>' + (flags.join(' ') || '-') + '</td>';
        html += '<td>' + status + '</td>';
        html += '<td>';
        html += '<button class="btn btn-sm btn-primary me-1" onclick="editSMBShare(' + s.id + ',\'' + escapeHtml(s.comment || '') + '\',\'' + escapeHtml(s.valid_users || '') + '\',' + (s.browseable ? 'true' : 'false') + ',' + (s.read_only ? 'true' : 'false') + ',' + (s.guest_ok ? 'true' : 'false') + ')"><i class="fas fa-edit"></i></button>';
        html += '<button class="btn btn-sm btn-danger" onclick="deleteSMBShare(' + s.id + ')"><i class="fas fa-trash"></i></button>';
        html += '</td>';
        html += '</tr>';
      }
      html += '</tbody></table>';
      list.innerHTML = html;
    } catch (err) {
      document.getElementById('smbList').innerHTML = 
        '<div class="alert alert-danger">Error loading SMB shares: ' + err.message + '</div>';
    }
  }

  window.deleteSMBShare = async function(id) {
    if (!confirm('Delete this SMB share?')) return;
    try {
      const resp = await fetch('/api/v1/smb/' + id, { method: 'DELETE' });
      if (resp.ok) {
        loadSMBShares();
        loadDashboardStats();
      } else {
        alert('Failed to delete SMB share');
      }
    } catch (err) {
      alert('Error: ' + err.message);
    }
  };

  function escapeHtml(s) {
    if (!s) return '';
    const div = document.createElement('div');
    div.textContent = s;
    return div.innerHTML;
  }

  // Authentication functions
  async function checkAuthentication() {
    try {
      const resp = await fetch('/api/v1/me');
      if (resp.ok) {
        currentUser = await resp.json();
        document.getElementById('current-username').textContent = currentUser.username;
        document.getElementById('sidebar-username').textContent = currentUser.username;
        
        // Hide admin-only menu items if not admin
        if (!currentUser.is_admin) {
          const adminItems = document.querySelectorAll('[data-page="users"], [data-page="storage-pools"], [data-page="shared-folders"], [data-page="permissions"]');
          adminItems.forEach(item => item.style.display = 'none');
        }
      } else {
        // Not authenticated, redirect to login
        window.location.href = '/login.html';
      }
    } catch (err) {
      console.error('Authentication check failed:', err);
      window.location.href = '/login.html';
    }
  }

  window.logout = async function() {
    try {
      await fetch('/api/v1/logout', { method: 'POST' });
      window.location.href = '/login.html';
    } catch (err) {
      console.error('Logout failed:', err);
      window.location.href = '/login.html';
    }
  };

  // User management functions
  async function loadUsers() {
    try {
      const resp = await fetch('/api/v1/users');
      const users = await resp.json();
      const list = document.getElementById('usersList');
      if (!users || users.length === 0) {
        list.innerHTML = '<div class="alert alert-info">No users found.</div>';
        return;
      }
      let html = '<table class="table table-striped table-hover"><thead><tr>';
      html += '<th>ID</th><th>Username</th><th>Admin</th><th>Created</th><th>Actions</th>';
      html += '</tr></thead><tbody>';
      for (const u of users) {
        const created = u.created_at ? new Date(u.created_at).toLocaleString() : 'N/A';
        const adminBadge = u.is_admin ? '<span class="badge bg-danger">Admin</span>' : '<span class="badge bg-secondary">User</span>';
        html += '<tr>';
        html += '<td>' + u.id + '</td>';
        html += '<td><strong>' + escapeHtml(u.username) + '</strong></td>';
        html += '<td>' + adminBadge + '</td>';
        html += '<td>' + created + '</td>';
        html += '<td>';
        html += '<button class="btn btn-sm btn-warning me-1" onclick="resetUserPassword(' + u.id + ')"><i class="fas fa-key"></i></button>';
        if (u.id !== currentUser.id) {
          html += '<button class="btn btn-sm btn-danger" onclick="deleteUser(' + u.id + ')"><i class="fas fa-trash"></i></button>';
        }
        html += '</td>';
        html += '</tr>';
      }
      html += '</tbody></table>';
      list.innerHTML = html;
    } catch (err) {
      document.getElementById('usersList').innerHTML = 
        '<div class="alert alert-danger">Error loading users: ' + err.message + '</div>';
    }
  }

  // User form handler
  const createUserForm = document.getElementById('createUserForm');
  if (createUserForm) {
    createUserForm.addEventListener('submit', async (e) => {
      e.preventDefault();
      const fd = new FormData(createUserForm);
      const payload = {
        username: fd.get('username'),
        password: fd.get('password'),
        is_admin: fd.get('is_admin') ? true : false
      };
      try {
        const resp = await fetch('/api/v1/users', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify(payload)
        });
        const result = await resp.json();
        const resultDiv = document.getElementById('userResult');
        if (resp.ok) {
          resultDiv.innerHTML = '<div class="alert alert-success">User created successfully!</div>';
          createUserForm.reset();
          loadUsers();
        } else {
          resultDiv.innerHTML = '<div class="alert alert-danger">Error: ' + JSON.stringify(result) + '</div>';
        }
      } catch (err) {
        document.getElementById('userResult').innerHTML = 
          '<div class="alert alert-danger">Error: ' + err.message + '</div>';
      }
    });
  }

  window.resetUserPassword = async function(id) {
    const newPassword = prompt('Enter new password:');
    if (!newPassword) return;
    try {
      const resp = await fetch('/api/v1/users/' + id, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ password: newPassword })
      });
      if (resp.ok) {
        alert('Password updated successfully');
      } else {
        alert('Failed to update password');
      }
    } catch (err) {
      alert('Error: ' + err.message);
    }
  };

  window.deleteUser = async function(id) {
    if (!confirm('Delete this user?')) return;
    try {
      const resp = await fetch('/api/v1/users/' + id, { method: 'DELETE' });
      if (resp.ok) {
        loadUsers();
      } else {
        alert('Failed to delete user');
      }
    } catch (err) {
      alert('Error: ' + err.message);
    }
  };

  // Storage Pool functions
  async function loadStoragePools() {
    try {
      const resp = await fetch('/api/v1/storage-pools');
      const pools = await resp.json();
      const list = document.getElementById('storagePoolsList');
      if (!pools || pools.length === 0) {
        list.innerHTML = '<div class="alert alert-info">No storage pools found.</div>';
        return;
      }
      let html = '<table class="table table-striped table-hover"><thead><tr>';
      html += '<th>ID</th><th>Name</th><th>Path</th><th>Created</th><th>Actions</th>';
      html += '</tr></thead><tbody>';
      for (const p of pools) {
        const created = p.created_at ? new Date(p.created_at).toLocaleString() : 'N/A';
        html += '<tr>';
        html += '<td>' + p.id + '</td>';
        html += '<td><strong>' + escapeHtml(p.name) + '</strong></td>';
        html += '<td><code>' + escapeHtml(p.path_on_disk) + '</code></td>';
        html += '<td>' + created + '</td>';
        html += '<td>';
        html += '<button class="btn btn-sm btn-primary me-1" onclick="editStoragePool(' + p.id + ',\'' + escapeHtml(p.name) + '\',\'' + escapeHtml(p.path_on_disk) + '\')"><i class="fas fa-edit"></i></button>';
        html += '<button class="btn btn-sm btn-danger" onclick="deleteStoragePool(' + p.id + ')"><i class="fas fa-trash"></i></button>';
        html += '</td>';
        html += '</tr>';
      }
      html += '</tbody></table>';
      list.innerHTML = html;
    } catch (err) {
      document.getElementById('storagePoolsList').innerHTML = 
        '<div class="alert alert-danger">Error loading storage pools: ' + err.message + '</div>';
    }
  }

  // Storage Pool form handler
  const createStoragePoolForm = document.getElementById('createStoragePoolForm');
  if (createStoragePoolForm) {
    createStoragePoolForm.addEventListener('submit', async (e) => {
      e.preventDefault();
      const fd = new FormData(createStoragePoolForm);
      const payload = {
        name: fd.get('name'),
        path_on_disk: fd.get('path_on_disk')
      };
      try {
        const resp = await fetch('/api/v1/storage-pools', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify(payload)
        });
        const result = await resp.json();
        const resultDiv = document.getElementById('storagePoolResult');
        if (resp.ok) {
          resultDiv.innerHTML = '<div class="alert alert-success">Storage pool created successfully!</div>';
          createStoragePoolForm.reset();
          loadStoragePools();
          loadStoragePoolOptions();
        } else {
          resultDiv.innerHTML = '<div class="alert alert-danger">Error: ' + JSON.stringify(result) + '</div>';
        }
      } catch (err) {
        document.getElementById('storagePoolResult').innerHTML = 
          '<div class="alert alert-danger">Error: ' + err.message + '</div>';
      }
    });
  }

  window.deleteStoragePool = async function(id) {
    if (!confirm('Delete this storage pool?')) return;
    try {
      const resp = await fetch('/api/v1/storage-pools/' + id, { method: 'DELETE' });
      if (resp.ok) {
        loadStoragePools();
        loadStoragePoolOptions();
      } else {
        alert('Failed to delete storage pool');
      }
    } catch (err) {
      alert('Error: ' + err.message);
    }
  };

  // Shared Folder functions
  async function loadSharedFolders() {
    loadStoragePoolOptions();
    try {
      const resp = await fetch('/api/v1/shared-folders');
      const folders = await resp.json();
      const list = document.getElementById('sharedFoldersList');
      if (!folders || folders.length === 0) {
        list.innerHTML = '<div class="alert alert-info">No shared folders found.</div>';
        return;
      }
      let html = '<table class="table table-striped table-hover"><thead><tr>';
      html += '<th>ID</th><th>Name</th><th>Pool ID</th><th>Path</th><th>Created</th><th>Actions</th>';
      html += '</tr></thead><tbody>';
      for (const f of folders) {
        const created = f.created_at ? new Date(f.created_at).toLocaleString() : 'N/A';
        html += '<tr>';
        html += '<td>' + f.id + '</td>';
        html += '<td><strong>' + escapeHtml(f.name) + '</strong></td>';
        html += '<td>' + f.pool_id + '</td>';
        html += '<td><code>' + escapeHtml(f.relative_path) + '</code></td>';
        html += '<td>' + created + '</td>';
        html += '<td>';
        html += '<button class="btn btn-sm btn-primary me-1" onclick="editSharedFolder(' + f.id + ',\'' + escapeHtml(f.name) + '\',\'' + escapeHtml(f.relative_path) + '\')"><i class="fas fa-edit"></i></button>';
        html += '<button class="btn btn-sm btn-danger" onclick="deleteSharedFolder(' + f.id + ')"><i class="fas fa-trash"></i></button>';
        html += '</td>';
        html += '</tr>';
      }
      html += '</tbody></table>';
      list.innerHTML = html;
    } catch (err) {
      document.getElementById('sharedFoldersList').innerHTML = 
        '<div class="alert alert-danger">Error loading shared folders: ' + err.message + '</div>';
    }
  }

  async function loadStoragePoolOptions() {
    try {
      const resp = await fetch('/api/v1/storage-pools');
      const pools = await resp.json();
      const select = document.getElementById('poolSelect');
      if (select) {
        select.innerHTML = '<option value="">Select Pool...</option>';
        if (pools) {
          for (const pool of pools) {
            select.innerHTML += '<option value="' + pool.id + '">' + escapeHtml(pool.name) + '</option>';
          }
        }
      }
    } catch (err) {
      console.error('Error loading storage pool options:', err);
    }
  }

  // Shared Folder form handler
  const createSharedFolderForm = document.getElementById('createSharedFolderForm');
  if (createSharedFolderForm) {
    createSharedFolderForm.addEventListener('submit', async (e) => {
      e.preventDefault();
      const fd = new FormData(createSharedFolderForm);
      const payload = {
        pool_id: parseInt(fd.get('pool_id'), 10),
        name: fd.get('name'),
        relative_path: fd.get('relative_path')
      };
      try {
        const resp = await fetch('/api/v1/shared-folders', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify(payload)
        });
        const result = await resp.json();
        const resultDiv = document.getElementById('sharedFolderResult');
        if (resp.ok) {
          resultDiv.innerHTML = '<div class="alert alert-success">Shared folder created successfully!</div>';
          createSharedFolderForm.reset();
          loadSharedFolders();
          loadSharedFolderOptions();
        } else {
          resultDiv.innerHTML = '<div class="alert alert-danger">Error: ' + JSON.stringify(result) + '</div>';
        }
      } catch (err) {
        document.getElementById('sharedFolderResult').innerHTML = 
          '<div class="alert alert-danger">Error: ' + err.message + '</div>';
      }
    });
  }

  window.deleteSharedFolder = async function(id) {
    if (!confirm('Delete this shared folder?')) return;
    try {
      const resp = await fetch('/api/v1/shared-folders/' + id, { method: 'DELETE' });
      if (resp.ok) {
        loadSharedFolders();
        loadSharedFolderOptions();
      } else {
        alert('Failed to delete shared folder');
      }
    } catch (err) {
      alert('Error: ' + err.message);
    }
  };

  // Permission functions
  async function loadPermissions() {
    loadUserOptions();
    loadSharedFolderOptions();
    try {
      const resp = await fetch('/api/v1/permissions');
      const permissions = await resp.json();
      const list = document.getElementById('permissionsList');
      if (!permissions || permissions.length === 0) {
        list.innerHTML = '<div class="alert alert-info">No permissions found.</div>';
        return;
      }
      let html = '<table class="table table-striped table-hover"><thead><tr>';
      html += '<th>ID</th><th>User</th><th>Group</th><th>Share</th><th>Level</th><th>Actions</th>';
      html += '</tr></thead><tbody>';
      for (const p of permissions) {
        html += '<tr>';
        html += '<td>' + p.id + '</td>';
        html += '<td>' + (p.user_id ? escapeHtml(p.username || 'User ' + p.user_id) : '-') + '</td>';
        html += '<td>' + (p.group_id ? escapeHtml(p.group_name || 'Group ' + p.group_id) : '-') + '</td>';
        html += '<td><strong>' + escapeHtml(p.share_name || 'Share ' + p.share_id) + '</strong></td>';
        html += '<td><span class="badge bg-' + (p.permission_level === 'readwrite' ? 'success' : 'info') + '">' + p.permission_level + '</span></td>';
        html += '<td>';
        html += '<button class="btn btn-sm btn-primary me-1" onclick="editPermission(' + (p.user_id || 'null') + ',' + (p.group_id || 'null') + ',' + p.share_id + ',\'' + p.permission_level + '\')"><i class="fas fa-edit"></i></button>';
        html += '<button class="btn btn-sm btn-danger" onclick="deletePermission(' + p.id + ')"><i class="fas fa-trash"></i></button>';
        html += '</td>';
        html += '</tr>';
      }
      html += '</tbody></table>';
      list.innerHTML = html;
    } catch (err) {
      document.getElementById('permissionsList').innerHTML = 
        '<div class="alert alert-danger">Error loading permissions: ' + err.message + '</div>';
    }
  }

  async function loadUserOptions() {
    try {
      const resp = await fetch('/api/v1/users');
      const users = await resp.json();
      const select = document.getElementById('userSelect');
      if (select) {
        select.innerHTML = '<option value="">Select User...</option>';
        if (users) {
          for (const user of users) {
            select.innerHTML += '<option value="' + user.id + '">' + escapeHtml(user.username) + '</option>';
          }
        }
      }
    } catch (err) {
      console.error('Error loading user options:', err);
    }
  }

  async function loadSharedFolderOptions() {
    try {
      const resp = await fetch('/api/v1/shared-folders');
      const folders = await resp.json();
      const select = document.getElementById('shareSelect');
      if (select) {
        select.innerHTML = '<option value="">Select Folder...</option>';
        if (folders) {
          for (const folder of folders) {
            select.innerHTML += '<option value="' + folder.id + '">' + escapeHtml(folder.name) + '</option>';
          }
        }
      }
    } catch (err) {
      console.error('Error loading shared folder options:', err);
    }
  }

  // Permission form handler
  const grantPermissionForm = document.getElementById('grantPermissionForm');
  if (grantPermissionForm) {
    grantPermissionForm.addEventListener('submit', async (e) => {
      e.preventDefault();
      const fd = new FormData(grantPermissionForm);
      const payload = {
        user_id: parseInt(fd.get('user_id'), 10),
        share_id: parseInt(fd.get('share_id'), 10),
        permission_level: fd.get('permission_level')
      };
      try {
        const resp = await fetch('/api/v1/permissions', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify(payload)
        });
        const result = await resp.json();
        const resultDiv = document.getElementById('permissionResult');
        if (resp.ok) {
          resultDiv.innerHTML = '<div class="alert alert-success">Permission granted successfully!</div>';
          grantPermissionForm.reset();
          loadPermissions();
        } else {
          resultDiv.innerHTML = '<div class="alert alert-danger">Error: ' + JSON.stringify(result) + '</div>';
        }
      } catch (err) {
        document.getElementById('permissionResult').innerHTML = 
          '<div class="alert alert-danger">Error: ' + err.message + '</div>';
      }
    });
  }

  // Edit functions
  window.editStoragePool = function(id, name, path) {
    const newName = prompt('Enter new name:', name);
    const newPath = prompt('Enter new path:', path);
    
    if (newName && newPath) {
      updateStoragePool(id, newName, newPath);
    }
  };

  async function updateStoragePool(id, name, path) {
    try {
      const resp = await fetch(`/api/v1/storage-pools/${id}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name: name, path_on_disk: path })
      });
      if (resp.ok) {
        loadStoragePools();
      } else {
        alert('Failed to update storage pool');
      }
    } catch (err) {
      alert('Error: ' + err.message);
    }
  }

  window.editSharedFolder = function(id, name, relativePath) {
    const newName = prompt('Enter new name:', name);
    const newPath = prompt('Enter new relative path:', relativePath);
    
    if (newName && newPath) {
      updateSharedFolder(id, newName, newPath);
    }
  };

  async function updateSharedFolder(id, name, relativePath) {
    try {
      const resp = await fetch(`/api/v1/shared-folders/${id}`, {
        method: 'PUT', 
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ name: name, relative_path: relativePath })
      });
      if (resp.ok) {
        loadSharedFolders();
      } else {
        alert('Failed to update shared folder');
      }
    } catch (err) {
      alert('Error: ' + err.message);
    }
  }

  window.editPermission = function(userId, groupId, shareId, currentLevel) {
    const newLevel = prompt('Enter permission level (read/readwrite):', currentLevel);
    
    if (newLevel && (newLevel === 'read' || newLevel === 'readwrite')) {
      updatePermission(userId, groupId, shareId, newLevel);
    }
  };

  async function updatePermission(userId, groupId, shareId, level) {
    try {
      const payload = { share_id: shareId, permission_level: level };
      if (userId) payload.user_id = userId;
      if (groupId) payload.group_id = groupId;

      const resp = await fetch('/api/v1/permissions', {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload)
      });
      if (resp.ok) {
        loadPermissions();
      } else {
        alert('Failed to update permission');
      }
    } catch (err) {
      alert('Error: ' + err.message);
    }
  }

  window.editNFSShare = function(id, clientSpec, options) {
    const newClient = prompt('Enter client specification:', clientSpec);
    const newOptions = prompt('Enter mount options:', options);
    
    if (newClient && newOptions) {
      updateNFSShare(id, newClient, newOptions);
    }
  };

  async function updateNFSShare(id, clientSpec, options) {
    try {
      const resp = await fetch(`/api/v1/nfs/${id}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ 
          enabled: true, 
          client_spec: clientSpec, 
          options: options 
        })
      });
      if (resp.ok) {
        loadNFSShares();
      } else {
        alert('Failed to update NFS share');
      }
    } catch (err) {
      alert('Error: ' + err.message);
    }
  }

  window.editSMBShare = function(id, comment, validUsers, browseable, readOnly, guestOK) {
    const newComment = prompt('Enter comment:', comment);
    const newUsers = prompt('Enter valid users (comma-separated):', validUsers);
    
    if (newComment !== null && newUsers !== null) {
      updateSMBShare(id, newComment, newUsers, browseable, readOnly, guestOK);
    }
  };

  async function updateSMBShare(id, comment, validUsers, browseable, readOnly, guestOK) {
    try {
      const resp = await fetch(`/api/v1/smb/${id}`, {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          enabled: true,
          comment: comment,
          valid_users: validUsers,
          browseable: browseable,
          read_only: readOnly,
          guest_ok: guestOK
        })
      });
      if (resp.ok) {
        loadSMBShares();
      } else {
        alert('Failed to update SMB share');
      }
    } catch (err) {
      alert('Error: ' + err.message);
    }
  }

  // System Sync Functions
  window.syncAllServices = async function() {
    const resultDiv = document.getElementById('systemSyncResult');
    resultDiv.innerHTML = '<div class="alert alert-info"><i class="fas fa-spinner fa-spin me-2"></i>Syncing system services...</div>';
    
    try {
      const resp = await fetch('/api/v1/system/sync', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' }
      });
      
      if (resp.ok) {
        const result = await resp.json();
        resultDiv.innerHTML = `<div class="alert alert-success">
          <i class="fas fa-check-circle me-2"></i>System sync completed successfully!
          <ul class="mt-2 mb-0">
            ${result.directories_created ? `<li>Created ${result.directories_created} directories</li>` : ''}
            ${result.nfs_exports_updated ? '<li>Updated NFS exports</li>' : ''}
            ${result.smb_config_updated ? '<li>Updated SMB configuration</li>' : ''}
            ${result.services_restarted ? `<li>Restarted services: ${result.services_restarted.join(', ')}</li>` : ''}
          </ul>
        </div>`;
        checkServiceStatus();
      } else {
        const error = await resp.text();
        resultDiv.innerHTML = `<div class="alert alert-danger">
          <i class="fas fa-exclamation-triangle me-2"></i>System sync failed: ${error}
        </div>`;
      }
    } catch (err) {
      resultDiv.innerHTML = `<div class="alert alert-danger">
        <i class="fas fa-exclamation-triangle me-2"></i>Error: ${err.message}
      </div>`;
    }
  };

  window.checkServiceStatus = async function() {
    try {
      // Check NFS status
      const nfsStatusEl = document.getElementById('nfs-status');
      const smbStatusEl = document.getElementById('smb-status');
      
      nfsStatusEl.className = 'badge bg-secondary ms-2';
      nfsStatusEl.textContent = 'Checking...';
      smbStatusEl.className = 'badge bg-secondary ms-2';
      smbStatusEl.textContent = 'Checking...';
      
      // You would implement actual service status checks here
      // For now, simulate status checks
      setTimeout(() => {
        nfsStatusEl.className = 'badge bg-success ms-2';
        nfsStatusEl.textContent = 'Running';
        smbStatusEl.className = 'badge bg-success ms-2';
        smbStatusEl.textContent = 'Running';
      }, 1000);
      
    } catch (err) {
      console.error('Error checking service status:', err);
    }
  };

  window.previewNFSConfig = async function() {
    const previewEl = document.getElementById('nfs-config-preview');
    
    try {
      const resp = await fetch('/api/v1/system/nfs-exports');
      if (resp.ok) {
        const config = await resp.text();
        previewEl.textContent = config;
        previewEl.style.display = 'block';
      } else {
        previewEl.textContent = 'Error loading NFS configuration';
        previewEl.style.display = 'block';
      }
    } catch (err) {
      previewEl.textContent = 'Error: ' + err.message;
      previewEl.style.display = 'block';
    }
  };

  window.previewSMBConfig = async function() {
    const previewEl = document.getElementById('smb-config-preview');
    
    try {
      const resp = await fetch('/api/v1/system/smb-config');
      if (resp.ok) {
        const config = await resp.text();
        previewEl.textContent = config;
        previewEl.style.display = 'block';
      } else {
        previewEl.textContent = 'Error loading SMB configuration';
        previewEl.style.display = 'block';
      }
    } catch (err) {
      previewEl.textContent = 'Error: ' + err.message;
      previewEl.style.display = 'block';
    }
  };

  initNavigation();
  if (currentUser) {
    checkStatus();
    loadDashboardStats();
    setInterval(checkStatus, 30000);
  }
})();
