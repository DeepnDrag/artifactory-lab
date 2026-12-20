#!/usr/bin/env bash
set -euo pipefail

PASSWORD="********"
REPO="myapp-local"
ART_URL="http://localhost:8081/artifactory"

versions=$(curl -fsS -u "admin:$PASSWORD" "$ART_URL/api/storage/$REPO/myapp/" \
  | grep -o '"uri" : "/[^"]*"' \
  | sed 's#"uri" : "/##; s#"##' \
  | sort -V)

latest=$(echo "$versions" | tail -n 1)

echo "Последняя версия: $latest"

file="myapp-$latest.tar.gz"

curl -fsS -u "admin:$PASSWORD" -o "/tmp/$file" \
  "$ART_URL/$REPO/myapp/$latest/$file"

rm -rf deploy && mkdir deploy

tar -xzf "/tmp/$file" -C deploy

echo "Развёрнута версия: $(cat deploy/VERSION)"