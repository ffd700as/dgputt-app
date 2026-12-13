#!/bin/bash
# List releases and tags for dgputt
# Usage: ./scripts/list-releases.sh [tf|prod|all]

BLUE='\033[0;34m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

TYPE=${1:-all}

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}  dgputt Releases${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

case $TYPE in
    tf)
        echo -e "${YELLOW}TestFlight Releases:${NC}"
        git tag -l "tf-*" --sort=-creatordate | head -20
        ;;
    prod)
        echo -e "${GREEN}Production Releases:${NC}"
        git tag -l "v*" --sort=-creatordate | head -20
        ;;
    all|*)
        echo -e "${GREEN}Production Releases:${NC}"
        git tag -l "v*" --sort=-creatordate | head -10
        echo ""
        echo -e "${YELLOW}TestFlight Releases:${NC}"
        git tag -l "tf-*" --sort=-creatordate | head -10
        ;;
esac

echo ""
echo -e "${CYAN}Tip: Use 'git show <tag>' to see tag details${NC}"
