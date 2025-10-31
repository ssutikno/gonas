#!/bin/bash

# Performance Test Script for GoNAS
echo "=== GoNAS Performance Testing ==="
echo

BASE_URL="http://localhost:8080"

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Check if the server is running
echo "Checking if server is running..."
if ! curl -s "$BASE_URL/api/v1/health" > /dev/null; then
    echo -e "${RED}Error: Server is not running at $BASE_URL${NC}"
    exit 1
fi
echo -e "${GREEN}Server is running${NC}"
echo

# Test concurrent requests to health endpoint
echo "=== Testing concurrent health checks ==="
echo "Making 100 concurrent requests to /api/v1/health..."
start_time=$(date +%s.%N)
for i in {1..100}; do
    curl -s "$BASE_URL/api/v1/health" > /dev/null &
done
wait
end_time=$(date +%s.%N)
duration=$(echo "$end_time - $start_time" | bc)
echo -e "${GREEN}Completed 100 concurrent requests in ${duration}s${NC}"
echo

# Test creating and listing groups under load
echo "=== Testing group operations under load ==="
echo "Creating 50 groups concurrently..."
start_time=$(date +%s.%N)
for i in {1..50}; do
    curl -s -X POST "$BASE_URL/api/v1/groups" \
         -H "Content-Type: application/json" \
         -d "{\"name\":\"load-test-group-$i\",\"description\":\"Load test group $i\"}" > /dev/null &
done
wait
end_time=$(date +%s.%N)
duration=$(echo "$end_time - $start_time" | bc)
echo -e "${GREEN}Created 50 groups in ${duration}s${NC}"

# Count how many groups were actually created
group_count=$(curl -s "$BASE_URL/api/v1/groups" | jq '. | length' 2>/dev/null || echo "0")
echo "Total groups in database: $group_count"
echo

# Test listing groups multiple times
echo "=== Testing concurrent read operations ==="
echo "Making 50 concurrent requests to list groups..."
start_time=$(date +%s.%N)
for i in {1..50}; do
    curl -s "$BASE_URL/api/v1/groups" > /dev/null &
done
wait
end_time=$(date +%s.%N)
duration=$(echo "$end_time - $start_time" | bc)
echo -e "${GREEN}Completed 50 concurrent read requests in ${duration}s${NC}"
echo

# Test NFS share operations
echo "=== Testing NFS share operations ==="
echo "Creating 20 NFS shares concurrently..."
start_time=$(date +%s.%N)
for i in {1..20}; do
    curl -s -X POST "$BASE_URL/api/v1/nfs" \
         -H "Content-Type: application/json" \
         -d "{\"share_id\":$i,\"client_spec\":\"192.168.1.0/24\",\"options\":\"rw,sync\"}" > /dev/null &
done
wait
end_time=$(date +%s.%N)
duration=$(echo "$end_time - $start_time" | bc)
echo -e "${GREEN}Created 20 NFS shares in ${duration}s${NC}"

nfs_count=$(curl -s "$BASE_URL/api/v1/nfs" | jq '. | length' 2>/dev/null || echo "0")
echo "Total NFS shares in database: $nfs_count"
echo

# Test SMB share operations
echo "=== Testing SMB share operations ==="
echo "Creating 20 SMB shares concurrently..."
start_time=$(date +%s.%N)
for i in {1..20}; do
    curl -s -X POST "$BASE_URL/api/v1/smb" \
         -H "Content-Type: application/json" \
         -d "{\"share_id\":$i,\"share_name\":\"perf-test-$i\",\"comment\":\"Performance test share $i\",\"browseable\":true,\"read_only\":false,\"guest_ok\":false}" > /dev/null &
done
wait
end_time=$(date +%s.%N)
duration=$(echo "$end_time - $start_time" | bc)
echo -e "${GREEN}Created 20 SMB shares in ${duration}s${NC}"

smb_count=$(curl -s "$BASE_URL/api/v1/smb" | jq '. | length' 2>/dev/null || echo "0")
echo "Total SMB shares in database: $smb_count"
echo

# Memory usage check
echo "=== Memory Usage Check ==="
if command -v ps &> /dev/null; then
    gonas_pid=$(pgrep gonas)
    if [ -n "$gonas_pid" ]; then
        memory_kb=$(ps -p $gonas_pid -o rss= | tr -d ' ')
        memory_mb=$((memory_kb / 1024))
        echo "GoNAS process memory usage: ${memory_mb}MB"
        if [ $memory_mb -lt 100 ]; then
            echo -e "${GREEN}Memory usage is within expected range (<100MB)${NC}"
        else
            echo -e "${YELLOW}Memory usage is higher than expected (>100MB)${NC}"
        fi
    else
        echo "Could not find GoNAS process"
    fi
else
    echo "ps command not available"
fi

echo
echo -e "${GREEN}=== Performance Testing Complete ===${NC}"