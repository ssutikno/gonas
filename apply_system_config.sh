#!/bin/bash

# Manual System Configuration Application
# This script demonstrates how to apply GoNAS configurations to the actual system

BASE_URL="http://localhost:8080/api/v1"
COOKIE="gonas_session=07cfd26c612d7e49034aa3723a301261a1618c73116baa93142b312dc97bdc2b;"

echo "================================================================"
echo "  GONAS SYSTEM CONFIGURATION APPLICATION"
echo "================================================================"
echo

echo "🔍 CURRENT STATUS:"
echo "=================="
echo "Checking existing system files..."
echo

if [ -f "/etc/exports.d/gonas.exports" ]; then
    echo "✅ NFS exports file exists: /etc/exports.d/gonas.exports"
else
    echo "❌ NFS exports file missing: /etc/exports.d/gonas.exports"
fi

if [ -f "/etc/samba/smb.conf.d/gonas.conf" ]; then
    echo "✅ SMB config file exists: /etc/samba/smb.conf.d/gonas.conf"
else
    echo "❌ SMB config file missing: /etc/samba/smb.conf.d/gonas.conf"
fi

echo

echo "📋 GENERATED CONFIGURATIONS:"
echo "============================="

echo "Retrieving configurations from GoNAS..."

# Create local versions of what would be written to system
mkdir -p local-config/{nfs,smb}

echo "NFS Exports Configuration:"
echo "--------------------------"
curl -s -H "Cookie: $COOKIE" $BASE_URL/system/nfs-exports | \
  jq -r '.exports[] | "\(.Path) \(.ClientSpec)(\(.Options))"' > local-config/nfs/gonas.exports

cat local-config/nfs/gonas.exports
echo

echo "SMB Configuration:"
echo "------------------"
curl -s -H "Cookie: $COOKIE" $BASE_URL/system/smb-config | \
  jq -r '.shares[] | "[\(.ShareName)]\npath = \(.Path)\ncomment = \(.Comment)\nbrowseable = \(if .Browseable then "yes" else "no" end)\nread only = \(if .ReadOnly then "yes" else "no" end)\nguest ok = \(if .GuestOK then "yes" else "no" end)\nvalid users = \(.ValidUsers)\n"' > local-config/smb/gonas.conf

cat local-config/smb/gonas.conf

echo "📁 LOCAL FILES CREATED:"
echo "======================="
echo "Created local copies of system configuration files:"
echo "• $(pwd)/local-config/nfs/gonas.exports"
echo "• $(pwd)/local-config/smb/gonas.conf"
echo

echo "🚀 TO APPLY TO SYSTEM (requires root):"
echo "======================================"
echo "To apply these configurations to the actual system, run:"
echo
echo "# Copy NFS configuration"
echo "sudo cp local-config/nfs/gonas.exports /etc/exports.d/"
echo "sudo chmod 644 /etc/exports.d/gonas.exports"
echo "sudo exportfs -ra"
echo
echo "# Copy SMB configuration"
echo "sudo cp local-config/smb/gonas.conf /etc/samba/smb.conf.d/"
echo "sudo chmod 644 /etc/samba/smb.conf.d/gonas.conf"
echo "sudo systemctl reload smbd"
echo
echo "# Or use GoNAS API with elevated privileges:"
echo "# sudo -u root curl -X POST -H 'Content-Type: application/json' \\"
echo "#   -d '{\"action\":\"apply_all\"}' http://localhost:8080/api/v1/system/sync"
echo

echo "⚠️  IMPORTANT NOTES:"
echo "==================="
echo "• GoNAS generates configurations but needs root to write system files"
echo "• The configurations shown are what WOULD be applied to the system"
echo "• Current system files don't exist because sync hasn't been run with root"
echo "• In production, GoNAS should run with appropriate privileges or use sudo"
echo

echo "================================================================"