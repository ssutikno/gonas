#!/bin/bash

# Comprehensive GoNAS Test Script
echo "=== GoNAS Complete Functionality Test ==="
echo

BASE_URL="http://localhost:8080"

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Test function
test_endpoint() {
    local method=$1
    local endpoint=$2
    local data=$3
    local expected_status=${4:-200}
    local description=$5
    
    echo -n "Testing $description... "
    
    if [ -n "$data" ]; then
        response=$(curl -s -w "\n%{http_code}" -X "$method" "$BASE_URL$endpoint" \
                   -H "Content-Type: application/json" -d "$data")
    else
        response=$(curl -s -w "\n%{http_code}" -X "$method" "$BASE_URL$endpoint")
    fi
    
    http_code=$(echo "$response" | tail -n1)
    body=$(echo "$response" | head -n -1)
    
    if [ "$http_code" -eq "$expected_status" ]; then
        echo -e "${GREEN}PASS${NC} ($http_code)"
        if [ "$method" = "GET" ] && [ -n "$body" ] && [ "$body" != "null" ]; then
            echo "  Response: $(echo "$body" | head -c 150)..."
        elif [ "$method" = "POST" ] && [ -n "$body" ]; then
            echo "  Created: $body"
        fi
    else
        echo -e "${RED}FAIL${NC} (Expected: $expected_status, Got: $http_code)"
        echo "  Response: $body"
    fi
    echo
}

# Test authentication endpoint
test_auth() {
    local username=$1
    local password=$2
    local description=$3
    
    echo -n "Testing $description... "
    
    response=$(curl -s -w "\n%{http_code}" -X POST "$BASE_URL/api/v1/login" \
               -H "Content-Type: application/json" \
               -d "{\"username\":\"$username\",\"password\":\"$password\"}")
    
    http_code=$(echo "$response" | tail -n1)
    body=$(echo "$response" | head -n -1)
    
    if [ "$http_code" -eq "200" ]; then
        echo -e "${GREEN}PASS${NC} ($http_code)"
        echo "  Response: $body"
    else
        echo -e "${RED}FAIL${NC} ($http_code)"
        echo "  Response: $body"
    fi
    echo
}

echo -e "${BLUE}=== 1. Health Check ===${NC}"
test_endpoint "GET" "/api/v1/health" "" 200 "Health endpoint"

echo -e "${BLUE}=== 2. User Management ===${NC}"
test_endpoint "GET" "/api/v1/users" "" 200 "List users"
test_endpoint "POST" "/api/v1/users" '{"username":"testuser","password":"testpass","is_admin":false}' 200 "Create regular user"
test_endpoint "POST" "/api/v1/users" '{"username":"testadmin","password":"adminpass","is_admin":true}' 200 "Create admin user"
test_endpoint "GET" "/api/v1/users" "" 200 "List users after creation"

echo -e "${BLUE}=== 3. Authentication ===${NC}"
test_auth "admin" "admin123" "Admin login with correct credentials"
test_auth "admin" "wrongpass" "Admin login with wrong password"
test_auth "testuser" "testpass" "Regular user login"
test_auth "nonexistent" "anypass" "Non-existent user login"

echo -e "${BLUE}=== 4. Group Management ===${NC}"
test_endpoint "GET" "/api/v1/groups" "" 200 "List groups"
test_endpoint "POST" "/api/v1/groups" '{"name":"developers","description":"Development team"}' 200 "Create developers group"
test_endpoint "POST" "/api/v1/groups" '{"name":"admins","description":"System administrators"}' 200 "Create admins group"
test_endpoint "GET" "/api/v1/groups" "" 200 "List groups after creation"

# Get group and user IDs for member management
GROUP_ID=$(curl -s "$BASE_URL/api/v1/groups" | jq -r '.[0].id // 1')
USER_ID=$(curl -s "$BASE_URL/api/v1/users" | jq -r '.[] | select(.username=="testuser") | .id // 2')

echo "Using Group ID: $GROUP_ID, User ID: $USER_ID"

test_endpoint "GET" "/api/v1/groups/$GROUP_ID/members" "" 200 "List group members (empty)"
test_endpoint "POST" "/api/v1/groups/$GROUP_ID/members" "{\"user_id\":$USER_ID}" 200 "Add user to group"
test_endpoint "GET" "/api/v1/groups/$GROUP_ID/members" "" 200 "List group members after addition"

echo -e "${BLUE}=== 5. Storage Pool Management ===${NC}"
test_endpoint "GET" "/api/v1/storage-pools" "" 200 "List storage pools"
test_endpoint "POST" "/api/v1/storage-pools" '{"name":"main-storage","path":"/tmp/gonas-test"}' 200 "Create storage pool"
test_endpoint "GET" "/api/v1/storage-pools" "" 200 "List storage pools after creation"

echo -e "${BLUE}=== 6. Shared Folder Management ===${NC}"
# Create test directory
mkdir -p /tmp/gonas-test

POOL_ID=$(curl -s "$BASE_URL/api/v1/storage-pools" | jq -r '.[0].id // 1')
echo "Using Pool ID: $POOL_ID"

test_endpoint "GET" "/api/v1/shared-folders" "" 200 "List shared folders"
test_endpoint "POST" "/api/v1/shared-folders" "{\"pool_id\":$POOL_ID,\"name\":\"documents\",\"relative_path\":\"docs\"}" 200 "Create shared folder"
test_endpoint "GET" "/api/v1/shared-folders" "" 200 "List shared folders after creation"

echo -e "${BLUE}=== 7. Permissions Management ===${NC}"
SHARE_ID=$(curl -s "$BASE_URL/api/v1/shared-folders" | jq -r '.[0].id // 1')
echo "Using Share ID: $SHARE_ID"

test_endpoint "GET" "/api/v1/permissions" "" 200 "List permissions"
test_endpoint "POST" "/api/v1/permissions" "{\"user_id\":$USER_ID,\"share_id\":$SHARE_ID,\"permission_level\":\"read\"}" 200 "Grant user read permission"
test_endpoint "POST" "/api/v1/permissions" "{\"group_id\":$GROUP_ID,\"share_id\":$SHARE_ID,\"permission_level\":\"readwrite\"}" 200 "Grant group readwrite permission"
test_endpoint "GET" "/api/v1/permissions" "" 200 "List permissions after grants"

echo -e "${BLUE}=== 8. NFS Share Management ===${NC}"
test_endpoint "GET" "/api/v1/nfs" "" 200 "List NFS shares"
test_endpoint "POST" "/api/v1/nfs" "{\"share_id\":$SHARE_ID,\"client_spec\":\"192.168.1.0/24\",\"options\":\"rw,sync,no_subtree_check\"}" 200 "Create NFS share"
test_endpoint "GET" "/api/v1/nfs" "" 200 "List NFS shares after creation"

echo -e "${BLUE}=== 9. SMB Share Management ===${NC}"
test_endpoint "GET" "/api/v1/smb" "" 200 "List SMB shares"
test_endpoint "POST" "/api/v1/smb" "{\"share_id\":$SHARE_ID,\"share_name\":\"documents\",\"comment\":\"Document share\",\"browseable\":true,\"read_only\":false,\"guest_ok\":false,\"valid_users\":\"testuser\"}" 200 "Create SMB share"
test_endpoint "GET" "/api/v1/smb" "" 200 "List SMB shares after creation"

echo -e "${BLUE}=== 10. Frontend Assets ===${NC}"
test_endpoint "GET" "/" "" 200 "Main HTML page"
test_endpoint "GET" "/login.html" "" 200 "Login page"
test_endpoint "GET" "/app.js" "" 200 "Application JavaScript"
test_endpoint "GET" "/assets/css/bootstrap.min.css" "" 200 "Bootstrap CSS"
test_endpoint "GET" "/assets/js/bootstrap.bundle.min.js" "" 200 "Bootstrap JS"

echo -e "${BLUE}=== 11. Error Handling ===${NC}"
test_endpoint "GET" "/api/v1/invalid-endpoint" "" 404 "Invalid endpoint (404 test)"
test_endpoint "POST" "/api/v1/users" '{"invalid": "json"}' 400 "Invalid JSON (400 test)"
test_endpoint "DELETE" "/api/v1/users/999999" "" 200 "Delete non-existent user"

echo -e "${BLUE}=== 12. Database State Summary ===${NC}"
echo "Final database state:"
sqlite3 data/gonas.db "SELECT 'Users: ' || COUNT(*) FROM users;"
sqlite3 data/gonas.db "SELECT 'Groups: ' || COUNT(*) FROM groups;"
sqlite3 data/gonas.db "SELECT 'Storage Pools: ' || COUNT(*) FROM storage_pools;"
sqlite3 data/gonas.db "SELECT 'Shared Folders: ' || COUNT(*) FROM shared_folders;"
sqlite3 data/gonas.db "SELECT 'Permissions: ' || COUNT(*) FROM permissions;"
sqlite3 data/gonas.db "SELECT 'Group Permissions: ' || COUNT(*) FROM group_permissions;"
sqlite3 data/gonas.db "SELECT 'NFS Shares: ' || COUNT(*) FROM nfs_shares;"
sqlite3 data/gonas.db "SELECT 'SMB Shares: ' || COUNT(*) FROM smb_shares;"

echo
echo -e "${GREEN}=== Testing Complete ===${NC}"