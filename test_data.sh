#!/bin/bash

# Test script to populate GoNAS with sample data

BASE_URL="http://localhost:8080/api/v1"

echo "Creating admin user..."
curl -s -X POST -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123","is_admin":true}' \
  $BASE_URL/users

echo -e "\nLogging in as admin..."
COOKIE=$(curl -s -X POST -H "Content-Type: application/json" \
  -d '{"username":"admin","password":"admin123"}' \
  $BASE_URL/login -D - | grep "Set-Cookie" | cut -d' ' -f2)

echo "Cookie: $COOKIE"

echo -e "\nCreating storage pools..."
curl -s -X POST -H "Content-Type: application/json" -H "Cookie: $COOKIE" \
  -d '{"name":"MainPool","path_on_disk":"/tmp/nas-test/pool1"}' \
  $BASE_URL/storage-pools

curl -s -X POST -H "Content-Type: application/json" -H "Cookie: $COOKIE" \
  -d '{"name":"BackupPool","path_on_disk":"/tmp/nas-test/pool2"}' \
  $BASE_URL/storage-pools

echo -e "\nCreating shared folders..."
curl -s -X POST -H "Content-Type: application/json" -H "Cookie: $COOKIE" \
  -d '{"pool_id":1,"name":"Documents","relative_path":"documents"}' \
  $BASE_URL/shared-folders

curl -s -X POST -H "Content-Type: application/json" -H "Cookie: $COOKIE" \
  -d '{"pool_id":1,"name":"Media","relative_path":"media"}' \
  $BASE_URL/shared-folders

curl -s -X POST -H "Content-Type: application/json" -H "Cookie: $COOKIE" \
  -d '{"pool_id":2,"name":"Backups","relative_path":"backups"}' \
  $BASE_URL/shared-folders

echo -e "\nCreating NFS shares..."
curl -s -X POST -H "Content-Type: application/json" -H "Cookie: $COOKIE" \
  -d '{"share_id":1,"export_path":"/srv/nfs/documents","clients":"192.168.1.0/24","options":"rw,sync,no_subtree_check"}' \
  $BASE_URL/nfs

curl -s -X POST -H "Content-Type: application/json" -H "Cookie: $COOKIE" \
  -d '{"share_id":2,"export_path":"/srv/nfs/media","clients":"192.168.1.0/24","options":"rw,sync,no_subtree_check"}' \
  $BASE_URL/nfs

echo -e "\nCreating SMB shares..."
curl -s -X POST -H "Content-Type: application/json" -H "Cookie: $COOKIE" \
  -d '{"share_id":1,"share_name":"documents","comment":"Document Share","valid_users":"admin","browseable":true,"read_only":false,"guest_ok":false}' \
  $BASE_URL/smb

curl -s -X POST -H "Content-Type: application/json" -H "Cookie: $COOKIE" \
  -d '{"share_id":2,"share_name":"media","comment":"Media Share","valid_users":"admin","browseable":true,"read_only":true,"guest_ok":true}' \
  $BASE_URL/smb

echo -e "\nSample data created successfully!"
echo "You can now test the system sync functionality."