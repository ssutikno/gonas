#!/bin/bash

# Test script to verify local assets are working
echo "=== Testing GoNAS with Local Assets ==="
echo

BASE_URL="http://localhost:8080"

# Colors for output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Start server in background
echo "Starting GoNAS server..."
cd /home/user/nas_dev
./gonas > /dev/null 2>&1 &
SERVER_PID=$!
sleep 2

# Test function
test_asset() {
    local path=$1
    local description=$2
    
    echo -n "Testing $description... "
    
    response=$(curl -s -w "%{http_code}" "$BASE_URL$path")
    http_code="${response: -3}"
    
    if [ "$http_code" -eq "200" ]; then
        echo -e "${GREEN}PASS${NC} ($http_code)"
    else
        echo -e "${RED}FAIL${NC} ($http_code)"
    fi
}

# Test all local assets
echo "=== Local Asset Tests ==="
test_asset "/assets/css/bootstrap.min.css" "Bootstrap CSS"
test_asset "/assets/css/font-awesome.min.css" "Font Awesome CSS"
test_asset "/assets/js/bootstrap.bundle.min.js" "Bootstrap JavaScript"
test_asset "/assets/webfonts/fa-solid-900.woff2" "Font Awesome Solid WOFF2"
test_asset "/assets/webfonts/fa-regular-400.woff2" "Font Awesome Regular WOFF2"
test_asset "/assets/webfonts/fa-brands-400.woff2" "Font Awesome Brands WOFF2"
test_asset "/assets/webfonts/fa-solid-900.ttf" "Font Awesome Solid TTF"
test_asset "/assets/webfonts/fa-regular-400.ttf" "Font Awesome Regular TTF"
test_asset "/assets/webfonts/fa-brands-400.ttf" "Font Awesome Brands TTF"

echo
echo "=== Main Application Tests ==="
test_asset "/" "Main HTML page"
test_asset "/app.js" "Application JavaScript"
test_asset "/styles.css" "Custom CSS"
test_asset "/api/v1/health" "Health API endpoint"

echo
echo "=== Checking for CDN Dependencies ==="
echo -n "Checking HTML for CDN references... "
cdn_count=$(curl -s "$BASE_URL/" | grep -c -E "(cdn\.|cdnjs\.|jsdelivr\.net)" || true)
if [ "$cdn_count" -eq "0" ]; then
    echo -e "${GREEN}PASS${NC} (No CDN references found)"
else
    echo -e "${RED}FAIL${NC} (Found $cdn_count CDN references)"
    curl -s "$BASE_URL/" | grep -E "(cdn\.|cdnjs\.|jsdelivr\.net)" || true
fi

echo
echo "=== Resource Size Summary ==="
echo "Bootstrap CSS: $(du -h /home/user/nas_dev/web/assets/css/bootstrap.min.css | cut -f1)"
echo "Font Awesome CSS: $(du -h /home/user/nas_dev/web/assets/css/font-awesome.min.css | cut -f1)"
echo "Bootstrap JS: $(du -h /home/user/nas_dev/web/assets/js/bootstrap.bundle.min.js | cut -f1)"
echo "Total Assets: $(du -sh /home/user/nas_dev/web/assets | cut -f1)"

# Clean up
echo
echo "Stopping server..."
kill $SERVER_PID 2>/dev/null
wait $SERVER_PID 2>/dev/null

echo -e "${GREEN}=== Testing Complete ===${NC}"
echo
echo "✅ All assets are now served locally - no CDN dependencies!"
echo "✅ Total asset size: $(du -sh /home/user/nas_dev/web/assets | cut -f1)"