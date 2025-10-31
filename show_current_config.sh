#!/bin/bash

# Display Current GoNAS System Configuration

BASE_URL="http://localhost:8080/api/v1"
COOKIE="gonas_session=07cfd26c612d7e49034aa3723a301261a1618c73116baa93142b312dc97bdc2b;"

echo "================================================================"
echo "  CURRENT GONAS SYSTEM CONFIGURATION"
echo "================================================================"
echo "Generated on: $(date)"
echo

echo "📊 CONFIGURATION SUMMARY:"
echo "========================="
NFS_COUNT=$(curl -s -H "Cookie: $COOKIE" $BASE_URL/system/nfs-exports | jq '.count')
SMB_COUNT=$(curl -s -H "Cookie: $COOKIE" $BASE_URL/system/smb-config | jq '.count')
echo "NFS Exports: $NFS_COUNT"
echo "SMB Shares: $SMB_COUNT"
echo

echo "📁 NFS EXPORTS CONFIGURATION"
echo "============================="
echo "File: /etc/exports.d/gonas.exports"
echo "Format: <path> <client_spec>(<options>)"
echo
curl -s -H "Cookie: $COOKIE" $BASE_URL/system/nfs-exports | jq -r '.exports[] | "\(.Path) \(.ClientSpec)(\(.Options)) # \(.ShareName)"'
echo

echo "💾 SMB/SAMBA CONFIGURATION"  
echo "============================"
echo "File: /etc/samba/smb.conf.d/gonas.conf"
echo
curl -s -H "Cookie: $COOKIE" $BASE_URL/system/smb-config | jq -r '.shares[] | "[\(.ShareName)]\npath = \(.Path)\ncomment = \(.Comment)\nbrowseable = \(if .Browseable then "yes" else "no" end)\nread only = \(if .ReadOnly then "yes" else "no" end)\nguest ok = \(if .GuestOK then "yes" else "no" end)\nvalid users = \(.ValidUsers)\n"'

echo "================================================================"
echo "🔧 CONFIGURATION DETAILS:"
echo "================================================================"
echo

echo "NFS Export Details:"
echo "------------------"
curl -s -H "Cookie: $COOKIE" $BASE_URL/system/nfs-exports | jq -r '.exports[] | "• \(.ShareName): \(.Path) → Clients: \(if .ClientSpec == "" then "any" else .ClientSpec end) (\(.Options))"'

echo
echo "SMB Share Details:"
echo "------------------"
curl -s -H "Cookie: $COOKIE" $BASE_URL/system/smb-config | jq -r '.shares[] | "• \(.ShareName): \(.Path) → \(.Comment) (Users: \(if .ValidUsers == "" then "guests allowed" else .ValidUsers end), R/O: \(.ReadOnly))"'

echo
echo "================================================================"
echo "✅ Configuration ready for system deployment"
echo "================================================================"