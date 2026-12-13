#!/bin/bash
# Build script for dgputt
# Usage: build android

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

print_usage() {
    echo -e "${BLUE}Usage:${NC}"
    echo "  build android  - Build Android appbundle (prod flavor)"
}

if [ $# -lt 1 ]; then
    print_usage
    exit 1
fi

case "$1" in
    android)
        echo -e "${BLUE}Building Android appbundle (prod flavor)...${NC}"
        flutter build appbundle --flavor prod --target lib/main_prod.dart --no-tree-shake-icons
        echo ""
        echo -e "${GREEN}✅ Android build succeeded!${NC}"
        ;;
    *)
        echo -e "${RED}Error: Unknown target '${1}'${NC}"
        print_usage
        exit 1
        ;;
esac
