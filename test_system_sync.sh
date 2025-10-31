#!/bin/bash

# Test script to simulate system sync with local files (no root required)

BASE_URL="http://localhost:8080/api/v1"
COOKIE="gonas_session=07cfd26c612d7e49034aa3723a301261a1618c73116baa93142b312dc97bdc2b;"

echo "Testing NFS configuration generation..."

# Create local test directories
mkdir -p test-config/{nfs,smb}

echo "Getting NFS exports configuration..."
curl -s -H "Cookie: $COOKIE" $BASE_URL/system/nfs-exports | jq -r '.exports[] | "\(.Path) \(.ClientSpec)(\(.Options))"' > test-config/nfs/exports.generated

echo "Generated NFS exports:"
cat test-config/nfs/exports.generated

echo -e "\nGetting SMB configuration..."
curl -s -H "Cookie: $COOKIE" $BASE_URL/system/smb-config | jq -r '.shares[] | "[\(.ShareName)]\npath = \(.Path)\ncomment = \(.Comment)\nbrowseable = \(if .Browseable then "yes" else "no" end)\nread only = \(if .ReadOnly then "yes" else "no" end)\nguest ok = \(if .GuestOK then "yes" else "no" end)\nvalid users = \(.ValidUsers)\n"' > test-config/smb/smb.conf.generated

echo "Generated SMB configuration:"
cat test-config/smb/smb.conf.generated

echo -e "\nTesting that new NFS share appears in configuration..."
grep -i backup test-config/nfs/exports.generated && echo "✅ New backup share found in NFS config!" || echo "❌ New backup share not found"

echo -e "\nDone! Configuration files generated successfully."
echo "In a production environment, these would be written to:"
echo "- /etc/exports.d/gonas.exports"
echo "- /etc/samba/smb.conf.d/gonas.conf"