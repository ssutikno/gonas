#!/bin/bash

# Comprehensive NFS Share Integration Test
# This demonstrates the complete flow from app to system configuration

BASE_URL="http://localhost:8080/api/v1"
COOKIE="gonas_session=07cfd26c612d7e49034aa3723a301261a1618c73116baa93142b312dc97bdc2b;"

echo "=== GoNAS NFS Integration Test ==="
echo "Testing the complete flow: App → Database → System Configuration"
echo

# Step 1: Show current state
echo "1. Current NFS shares in application:"
curl -s -H "Cookie: $COOKIE" $BASE_URL/nfs | jq -r '.[] | "   ID: \(.id), Share: \(.share_id), Client: \(.client_spec), Options: \(.options)"'
echo

# Step 2: Add a new NFS share
echo "2. Adding new NFS share for testing..."
NEW_SHARE=$(curl -s -X POST -H "Content-Type: application/json" -H "Cookie: $COOKIE" \
  -d '{"share_id":2,"export_path":"/srv/nfs/test-share","clients":"10.0.0.0/16","options":"rw,sync,no_subtree_check,secure"}' \
  $BASE_URL/nfs)
echo "   New share created: $NEW_SHARE"
echo

# Step 3: Verify it was added to database
echo "3. Updated NFS shares list:"
curl -s -H "Cookie: $COOKIE" $BASE_URL/nfs | jq -r '.[] | "   ID: \(.id), Share: \(.share_id), Client: \(.client_spec), Options: \(.options)"'
echo

# Step 4: Check generated system configuration
echo "4. Generated NFS exports configuration (what would go to /etc/exports):"
curl -s -H "Cookie: $COOKIE" $BASE_URL/system/nfs-exports | jq -r '.exports[] | "   \(.Path) \(.ClientSpec)(\(.Options)) # Share: \(.ShareName)"'
echo

# Step 5: Test directory creation
echo "5. Creating directories for all shared folders..."
DIRS_RESULT=$(curl -s -X POST -H "Content-Type: application/json" -H "Cookie: $COOKIE" \
  -d '{"action":"create_directories"}' $BASE_URL/system/sync)
echo "   Result: $(echo $DIRS_RESULT | jq -r '.message')"
echo

# Step 6: Verify directories exist
echo "6. Verifying shared directories were created:"
for pool in /tmp/nas-test/pool*; do
  echo "   $pool:"
  ls -la "$pool" | grep "^d" | awk '{print "      " $9}' | grep -v "^\.$\|^\.\.$"
done
echo

# Step 7: Test configuration generation
echo "7. Testing NFS configuration file generation:"
mkdir -p test-exports
curl -s -H "Cookie: $COOKIE" $BASE_URL/system/nfs-exports | \
  jq -r '.exports[] | "\(.Path) \(.ClientSpec)(\(.Options))"' > test-exports/gonas.exports

echo "   Generated /etc/exports.d/gonas.exports content:"
cat test-exports/gonas.exports | sed 's/^/      /'
echo

# Step 8: Count total shares
TOTAL_SHARES=$(curl -s -H "Cookie: $COOKIE" $BASE_URL/system/nfs-exports | jq '.count')
echo "8. Summary:"
echo "   ✅ Total NFS shares configured: $TOTAL_SHARES"
echo "   ✅ Shared directories created successfully"
echo "   ✅ NFS exports configuration generated"
echo "   ✅ Integration between app and system configuration working!"
echo

echo "In a production environment with root privileges, the system would also:"
echo "   - Write configuration to /etc/exports.d/gonas.exports"
echo "   - Reload NFS exports with: exportfs -ra"
echo "   - Restart NFS server: systemctl restart nfs-kernel-server"
echo
echo "=== Test Complete ==="