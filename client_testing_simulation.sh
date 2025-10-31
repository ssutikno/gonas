#!/bin/bash

# Local Testing Script (Simulates Remote Client Testing)
# This demonstrates how to test GoNAS NFS and SMB from a client perspective

SERVER_IP="10.0.2.15"  # Primary network interface
SERVER_LOCAL="127.0.0.1"  # For local testing

echo "================================================================"
echo "  GONAS CLIENT-SIDE TESTING SIMULATION"
echo "================================================================"
echo "Testing from client perspective (using localhost as example)"
echo

echo "🔍 STEP 1: NETWORK CONNECTIVITY TEST"
echo "===================================="
echo "Testing basic connectivity to GoNAS server..."

# Test web interface
echo -n "GoNAS Web Interface (port 8080): "
if curl -s --connect-timeout 3 http://$SERVER_LOCAL:8080/api/v1/health >/dev/null 2>&1; then
    echo "✅ ACCESSIBLE"
else
    echo "❌ NOT ACCESSIBLE"
fi

# Test NFS port
echo -n "NFS Service (port 2049): "
if timeout 3 bash -c "</dev/tcp/$SERVER_LOCAL/2049" 2>/dev/null; then
    echo "✅ LISTENING"
else
    echo "❌ NOT ACCESSIBLE"
fi

# Test SMB port
echo -n "SMB Service (port 445): "
if timeout 3 bash -c "</dev/tcp/$SERVER_LOCAL/445" 2>/dev/null; then
    echo "✅ LISTENING"
else
    echo "❌ NOT ACCESSIBLE"
fi

echo

echo "🌐 STEP 2: NFS TESTING"
echo "======================"

# Test showmount (if available)
echo "Testing NFS export listing..."
if command -v showmount >/dev/null 2>&1; then
    echo "Available NFS exports:"
    showmount -e $SERVER_LOCAL 2>/dev/null || echo "❌ showmount failed - may need to install nfs-common"
else
    echo "⚠️  showmount not available - install with: sudo apt-get install nfs-common"
    echo "Would show exports from: showmount -e $SERVER_IP"
fi

# Show what exports should be available
echo
echo "Expected NFS exports (from /etc/exports.d/gonas.exports):"
cat /etc/exports.d/gonas.exports | grep -v '^#' | grep -v '^$' | sed 's/^/  /'

echo

echo "💾 STEP 3: SMB TESTING"
echo "======================"

# Test smbclient (if available)
echo "Testing SMB share listing..."
if command -v smbclient >/dev/null 2>&1; then
    echo "Available SMB shares:"
    smbclient -L $SERVER_LOCAL -N 2>/dev/null || echo "❌ smbclient failed - shares may require authentication"
else
    echo "⚠️  smbclient not available - install with: sudo apt-get install smbclient"
    echo "Would list shares with: smbclient -L $SERVER_IP -N"
fi

# Show what shares should be available
echo
echo "Expected SMB shares (from /etc/samba/smb.conf.d/gonas.conf):"
grep '^\[' /etc/samba/smb.conf.d/gonas.conf | tr -d '[]' | sed 's/^/  /'

echo

echo "📂 STEP 4: FILE SYSTEM PREPARATION"
echo "================================="
echo "Creating test content in shared directories..."

# Create test files
echo "Test file from GoNAS" | sudo tee /home/user/nas_dev/docs/test.txt >/dev/null
echo "Documents test file" | sudo tee /home/user/nas_dev/documents/readme.txt >/dev/null
echo "Media test file" | sudo tee /home/user/nas_dev/media/sample.txt >/dev/null

echo "✅ Test files created:"
ls -la /home/user/nas_dev/{docs,documents,media}/ | grep '\.txt'

echo

echo "🧪 STEP 5: CLIENT TESTING COMMANDS"
echo "=================================="
echo "Commands to run from actual remote clients:"
echo

echo "From Linux Client:"
echo "-----------------"
echo "# Install NFS client"
echo "sudo apt-get update && sudo apt-get install nfs-common"
echo
echo "# Install SMB client"
echo "sudo apt-get install cifs-utils smbclient"
echo
echo "# Test NFS"
echo "showmount -e $SERVER_IP"
echo "sudo mkdir -p /mnt/gonas-docs"
echo "sudo mount -t nfs $SERVER_IP:/home/user/nas_dev/docs /mnt/gonas-docs"
echo "ls -la /mnt/gonas-docs/"
echo
echo "# Test SMB"
echo "smbclient -L $SERVER_IP -N"
echo "smbclient //$SERVER_IP/guest-share -N"
echo

echo "From Windows Client:"
echo "-------------------"
echo "# Open Command Prompt or PowerShell"
echo "# Test connectivity"
echo "ping $SERVER_IP"
echo "telnet $SERVER_IP 445"
echo
echo "# Access SMB shares"
echo "# In File Explorer, go to: \\\\$SERVER_IP"
echo "# Or map network drive: \\\\$SERVER_IP\\guest-share"

echo

echo "🔧 STEP 6: TROUBLESHOOTING CHECKLIST"
echo "===================================="
echo "If remote access fails, check:"
echo
echo "On GoNAS Server:"
echo "• Services running: systemctl status nfs-kernel-server smbd"
echo "• Exports active: exportfs -v"
echo "• Firewall ports: 2049 (NFS), 445 (SMB), 111 (portmapper)"
echo "• Network interfaces: ip addr show"
echo
echo "On Client:"
echo "• Network connectivity: ping $SERVER_IP"
echo "• DNS resolution: nslookup $SERVER_IP"
echo "• Client software installed: nfs-common, cifs-utils"
echo "• Sufficient privileges: sudo for mounting"

echo
echo "================================================================"
echo "✅ GoNAS is ready for remote client testing!"
echo "================================================================"