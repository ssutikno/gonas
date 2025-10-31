#!/bin/bash

# Authenticated GoNAS Test Script
echo "=== GoNAS Authenticated Testing ==="
echo

BASE_URL="http://localhost:8080"
COOKIE_FILE="/tmp/gonas_cookies.txt"

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Clean up old cookies
rm -f $COOKIE_FILE

echo -e "${BLUE}=== 1. Authentication Test ===${NC}"
echo -n "Logging in as admin... "
response=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/api/v1/login" \
           -H "Content-Type: application/json" \
           -d '{"username":"admin","password":"admin123"}' \
           -c $COOKIE_FILE)

http_code=$(echo "$response" | tail -n1)
body=$(echo "$response" | head -n -1)

if [ "$http_code" -eq "200" ]; then
    echo -e "${GREEN}SUCCESS${NC}"
    echo "Logged in as: $(echo "$body" | jq -r '.user.username')"
else
    echo -e "${RED}FAILED${NC} ($http_code)"
    echo "Response: $body"
    exit 1
fi
echo

# Test function with authentication
test_authenticated() {
    local method=$1
    local endpoint=$2
    local data=$3
    local description=$4
    
    echo -n "Testing $description... "
    
    if [ -n "$data" ]; then
        response=$(curl -s -w "\n%{http_code}" -X "$method" "$BASE_URL$endpoint" \
                   -H "Content-Type: application/json" -d "$data" -b $COOKIE_FILE)
    else
        response=$(curl -s -w "\n%{http_code}" -X "$method" "$BASE_URL$endpoint" -b $COOKIE_FILE)
    fi
    
    http_code=$(echo "$response" | tail -n1)
    body=$(echo "$response" | head -n -1)
    
    if [ "$http_code" -eq "200" ]; then
        echo -e "${GREEN}PASS${NC}"
        if [ "$method" = "POST" ]; then
            echo "  Created: $(echo "$body" | jq -r '.id // .status // "N/A"')"
        fi
    else
        echo -e "${RED}FAIL${NC} ($http_code)"
        echo "  Response: $body"
    fi
    echo
}

echo -e "${BLUE}=== 2. User Management (Authenticated) ===${NC}"
test_authenticated "GET" "/api/v1/users" "" "List all users"
test_authenticated "POST" "/api/v1/users" '{"username":"john","password":"john123","is_admin":false}' "Create regular user (john)"
test_authenticated "POST" "/api/v1/users" '{"username":"jane","password":"jane123","is_admin":true}' "Create admin user (jane)"
test_authenticated "GET" "/api/v1/users" "" "List users after creation"

echo -e "${BLUE}=== 3. Storage Pool Management ===${NC}"
# Create test directory
mkdir -p /tmp/gonas-storage

test_authenticated "GET" "/api/v1/storage-pools" "" "List storage pools"
test_authenticated "POST" "/api/v1/storage-pools" '{"name":"main-pool","path":"/tmp/gonas-storage"}' "Create storage pool"
test_authenticated "GET" "/api/v1/storage-pools" "" "List storage pools after creation"

echo -e "${BLUE}=== 4. Shared Folder Management ===${NC}"
# Get pool ID
POOL_ID=$(curl -s "$BASE_URL/api/v1/storage-pools" -b $COOKIE_FILE | jq -r '.[0].id // 1')
echo "Using Pool ID: $POOL_ID"

test_authenticated "GET" "/api/v1/shared-folders" "" "List shared folders"
test_authenticated "POST" "/api/v1/shared-folders" "{\"pool_id\":$POOL_ID,\"name\":\"documents\",\"relative_path\":\"docs\"}" "Create shared folder"
test_authenticated "GET" "/api/v1/shared-folders" "" "List shared folders after creation"

echo -e "${BLUE}=== 5. Permission Management ===${NC}"
# Get user and share IDs
USER_ID=$(curl -s "$BASE_URL/api/v1/users" -b $COOKIE_FILE | jq -r '.[] | select(.username=="john") | .id')
SHARE_ID=$(curl -s "$BASE_URL/api/v1/shared-folders" -b $COOKIE_FILE | jq -r '.[0].id // 1')
GROUP_ID=$(curl -s "$BASE_URL/api/v1/groups" | jq -r '.[0].id // 1')

echo "Using User ID: $USER_ID, Share ID: $SHARE_ID, Group ID: $GROUP_ID"

test_authenticated "GET" "/api/v1/permissions" "" "List permissions"
test_authenticated "POST" "/api/v1/permissions" "{\"user_id\":$USER_ID,\"share_id\":$SHARE_ID,\"permission_level\":\"read\"}" "Grant user read permission"
test_authenticated "POST" "/api/v1/permissions" "{\"group_id\":$GROUP_ID,\"share_id\":$SHARE_ID,\"permission_level\":\"readwrite\"}" "Grant group readwrite permission"
test_authenticated "GET" "/api/v1/permissions" "" "List permissions after grants"

echo -e "${BLUE}=== 6. Group Member Management ===${NC}"
test_authenticated "GET" "/api/v1/groups/$GROUP_ID/members" "" "List group members"
test_authenticated "POST" "/api/v1/groups/$GROUP_ID/members" "{\"user_id\":$USER_ID}" "Add user to group"
test_authenticated "GET" "/api/v1/groups/$GROUP_ID/members" "" "List group members after addition"

echo -e "${BLUE}=== 7. NFS & SMB Shares ===${NC}"
test_authenticated "POST" "/api/v1/nfs" "{\"share_id\":$SHARE_ID,\"client_spec\":\"192.168.1.0/24\",\"options\":\"rw,sync,no_subtree_check\"}" "Create NFS share"
test_authenticated "POST" "/api/v1/smb" "{\"share_id\":$SHARE_ID,\"share_name\":\"documents\",\"comment\":\"Documents share\",\"browseable\":true,\"read_only\":false,\"guest_ok\":false,\"valid_users\":\"john,jane\"}" "Create SMB share"

echo -e "${BLUE}=== 8. Final Database State ===${NC}"
echo "Database contents:"
sqlite3 data/gonas.db "SELECT 'Users: ' || COUNT(*) FROM users;"
sqlite3 data/gonas.db "SELECT 'Groups: ' || COUNT(*) FROM groups;"
sqlite3 data/gonas.db "SELECT 'Storage Pools: ' || COUNT(*) FROM storage_pools;"
sqlite3 data/gonas.db "SELECT 'Shared Folders: ' || COUNT(*) FROM shared_folders;"
sqlite3 data/gonas.db "SELECT 'User Permissions: ' || COUNT(*) FROM permissions;"
sqlite3 data/gonas.db "SELECT 'Group Permissions: ' || COUNT(*) FROM group_permissions;"
sqlite3 data/gonas.db "SELECT 'Group Members: ' || COUNT(*) FROM group_members;"
sqlite3 data/gonas.db "SELECT 'NFS Shares: ' || COUNT(*) FROM nfs_shares;"
sqlite3 data/gonas.db "SELECT 'SMB Shares: ' || COUNT(*) FROM smb_shares;"

echo -e "${BLUE}=== 9. Logout Test ===${NC}"
echo -n "Testing logout... "
response=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/api/v1/logout" -b $COOKIE_FILE)
http_code=$(echo "$response" | tail -n1)

if [ "$http_code" -eq "200" ]; then
    echo -e "${GREEN}SUCCESS${NC}"
else
    echo -e "${RED}FAILED${NC} ($http_code)"
fi

# Test that we're logged out
echo -n "Verifying logout (should be unauthorized)... "
response=$(curl -s -w "\n%{http_code}" "$BASE_URL/api/v1/users" -b $COOKIE_FILE)
http_code=$(echo "$response" | tail -n1)

if [ "$http_code" -eq "401" ] || [ "$http_code" -eq "403" ]; then
    echo -e "${GREEN}SUCCESS${NC} (Properly unauthorized)"
else
    echo -e "${RED}FAILED${NC} (Still authenticated: $http_code)"
fi

# Cleanup
rm -f $COOKIE_FILE

echo
echo -e "${GREEN}=== Complete Feature Testing Finished ===${NC}"