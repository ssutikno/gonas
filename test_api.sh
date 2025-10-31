#!/bin/bash

# GoNAS API Test Script
echo "=== GoNAS API Testing ==="
echo

BASE_URL="http://localhost:8080"

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Test function
test_endpoint() {
    local method=$1
    local endpoint=$2
    local data=$3
    local expected_status=${4:-200}
    
    echo -n "Testing $method $endpoint... "
    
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
            echo "  Response: $body" | head -c 100
            echo
        fi
    else
        echo -e "${RED}FAIL${NC} (Expected: $expected_status, Got: $http_code)"
        echo "  Response: $body"
    fi
    echo
}

# Health check
echo "=== Health Check ==="
test_endpoint "GET" "/api/v1/health"

# Groups API
echo "=== Groups API ==="
test_endpoint "GET" "/api/v1/groups"
test_endpoint "POST" "/api/v1/groups" '{"name":"api-test-group","description":"Created by API test"}'
test_endpoint "GET" "/api/v1/groups"

# Get group ID for member operations
GROUP_ID=$(curl -s "$BASE_URL/api/v1/groups" | jq -r '.[0].id // 1')
echo "Using group ID: $GROUP_ID"

test_endpoint "GET" "/api/v1/groups/$GROUP_ID/members"

# NFS Shares API
echo "=== NFS Shares API ==="
test_endpoint "GET" "/api/v1/nfs"
test_endpoint "POST" "/api/v1/nfs" '{"share_id":10,"client_spec":"*","options":"rw,sync,no_subtree_check"}'
test_endpoint "GET" "/api/v1/nfs"
test_endpoint "PUT" "/api/v1/nfs/1" '{"enabled":true,"client_spec":"192.168.1.0/24","options":"ro,sync"}'
test_endpoint "GET" "/api/v1/nfs"
test_endpoint "DELETE" "/api/v1/nfs/1"
test_endpoint "GET" "/api/v1/nfs"

# SMB Shares API
echo "=== SMB Shares API ==="
test_endpoint "GET" "/api/v1/smb"
test_endpoint "POST" "/api/v1/smb" '{"share_id":10,"share_name":"api-test","comment":"API test share","browseable":true,"read_only":false,"guest_ok":false,"valid_users":"testuser"}'
test_endpoint "GET" "/api/v1/smb"
test_endpoint "PUT" "/api/v1/smb/1" '{"enabled":false,"comment":"Updated by API test","browseable":false,"read_only":true,"guest_ok":true,"valid_users":"admin,user"}'
test_endpoint "GET" "/api/v1/smb"
test_endpoint "DELETE" "/api/v1/smb/1"
test_endpoint "GET" "/api/v1/smb"

# Error handling tests
echo "=== Error Handling ==="
test_endpoint "GET" "/api/v1/invalid" "" 404
test_endpoint "POST" "/api/v1/groups" '{"invalid": json}' 400
test_endpoint "DELETE" "/api/v1/nfs/999" "" 200
test_endpoint "PUT" "/api/v1/smb/999" '{"enabled":true}' 200

# Static files
echo "=== Static Files ==="
test_endpoint "GET" "/" "" 200
test_endpoint "GET" "/app.js" "" 200
test_endpoint "GET" "/styles.css" "" 200

echo -e "${GREEN}=== Testing Complete ===${NC}"