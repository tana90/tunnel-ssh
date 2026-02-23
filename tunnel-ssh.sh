#!/bin/bash

# 🔒 Secure connection to personal laptop via SSH tunnel
# Usage: ./connect.sh <MODE> <IP> [PASSWORD] [USER]
#
# Modes:
#   ssh  - Direct SSH session (logged in, ready to use)
#   rd   - Remote Desktop via SSH tunnel (VNC over localhost)
#
# Examples:
#   ./connect.sh ssh 192.168.0.7 parola123
#   ./connect.sh rd  192.168.0.7 parola123
#   ./connect.sh --stop

# Colors
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

# Handle --stop
if [ "$1" == "--stop" ]; then
    if [ -f /tmp/.ssh_tunnel_pid ]; then
        SAVED_PID=$(cat /tmp/.ssh_tunnel_pid)
        kill ${SAVED_PID} 2>/dev/null && echo -e "${GREEN}✅ Tunel oprit (PID: ${SAVED_PID})${NC}" || echo -e "${RED}❌ Tunelul nu mai rulează.${NC}"
        rm -f /tmp/.ssh_tunnel_pid
    else
        echo -e "${RED}❌ Nu am găsit un tunel activ.${NC}"
    fi
    exit 0
fi

# Parameters
MODE="${1}"
REMOTE_IP="${2}"
SSH_PASS="${3:-}"
SSH_USER="${4:-tana}"
VNC_PORT="5901"
VNC_REMOTE_PORT="5900"

if [ -z "$MODE" ] || [ -z "$REMOTE_IP" ]; then
    echo -e "${RED}❌ Parametri lipsă!${NC}"
    echo ""
    echo "Usage: ./connect.sh <MODE> <IP> [PASSWORD] [USER]"
    echo ""
    echo "  MODE     - ssh (terminal) sau rd (remote desktop)"
    echo "  IP       - IP-ul laptopului (ex: 192.168.0.7)"
    echo "  PASSWORD - Parola SSH (optional)"
    echo "  USER     - SSH user (default: tana)"
    echo ""
    echo "Exemple:"
    echo "  ./connect.sh ssh 192.168.0.7 parola123"
    echo "  ./connect.sh rd  192.168.0.7 parola123"
    echo "  ./connect.sh --stop"
    exit 1
fi

if [ "$MODE" != "ssh" ] && [ "$MODE" != "rd" ]; then
    echo -e "${RED}❌ Mode invalid: ${MODE}. Folosește 'ssh' sau 'rd'${NC}"
    exit 1
fi

# Check port reachable
echo -e "${YELLOW}🔍 Verific ${REMOTE_IP}...${NC}"
if ! nc -z -w 3 "${REMOTE_IP}" 22 &>/dev/null; then
    echo -e "${RED}❌ Nu ajung la ${REMOTE_IP}:22${NC}"
    exit 1
fi
echo -e "${GREEN}✅ OK!${NC}"

# Check sshpass when password is provided
if [ -n "$SSH_PASS" ]; then
    if ! command -v sshpass &>/dev/null; then
        echo -e "${YELLOW}📦 Instalez sshpass...${NC}"
        brew install esolitos/ipa/sshpass 2>/dev/null || {
            echo -e "${RED}❌ Nu pot instala sshpass. Rulează: brew install esolitos/ipa/sshpass${NC}"
            exit 1
        }
    fi
fi

# Helper: build ssh command prefix
ssh_cmd() {
    if [ -n "$SSH_PASS" ]; then
        echo "sshpass -p ${SSH_PASS} ssh -o StrictHostKeyChecking=no"
    else
        echo "ssh -o StrictHostKeyChecking=no"
    fi
}

# ─────────────────────────────────────────
# MODE: SSH - direct terminal session
# ─────────────────────────────────────────
if [ "$MODE" == "ssh" ]; then
    echo -e "${GREEN}🖥️  Conectare SSH la ${SSH_USER}@${REMOTE_IP}...${NC}"
    echo ""
    if [ -n "$SSH_PASS" ]; then
        sshpass -p "${SSH_PASS}" ssh -o StrictHostKeyChecking=no "${SSH_USER}@${REMOTE_IP}"
    else
        ssh -o StrictHostKeyChecking=no "${SSH_USER}@${REMOTE_IP}"
    fi
    exit 0
fi

# ─────────────────────────────────────────
# MODE: RD - Remote Desktop via SSH tunnel
# ─────────────────────────────────────────

# Kill existing tunnel
EXISTING_PID=$(lsof -ti tcp:${VNC_PORT} -sTCP:LISTEN 2>/dev/null || true)
if [ -n "$EXISTING_PID" ]; then
    echo -e "${YELLOW}⚠️  Opresc tunelul vechi (PID: ${EXISTING_PID})...${NC}"
    kill ${EXISTING_PID} 2>/dev/null || true
    sleep 1
fi

# Start SSH tunnel
echo -e "${YELLOW}🔐 Pornesc tunelul SSH...${NC}"
if [ -n "$SSH_PASS" ]; then
    sshpass -p "${SSH_PASS}" ssh -L ${VNC_PORT}:localhost:${VNC_REMOTE_PORT} "${SSH_USER}@${REMOTE_IP}" -N -f -o StrictHostKeyChecking=no
else
    ssh -L ${VNC_PORT}:localhost:${VNC_REMOTE_PORT} "${SSH_USER}@${REMOTE_IP}" -N -f -o StrictHostKeyChecking=no
fi

# Verify
sleep 2
TUNNEL_PID=$(lsof -ti tcp:${VNC_PORT} -sTCP:LISTEN 2>/dev/null || true)
if [ -z "$TUNNEL_PID" ]; then
    echo -e "${RED}❌ Tunelul nu a pornit.${NC}"
    exit 1
fi

echo "${TUNNEL_PID}" > /tmp/.ssh_tunnel_pid

# Open VNC
echo -e "${YELLOW}🖥️  Deschid Remote Desktop...${NC}"
open "vnc://localhost:${VNC_PORT}"

echo -e "${GREEN}🎉 Conectat! (PID: ${TUNNEL_PID})${NC}"
echo -e "   Stop: ${YELLOW}./connect.sh --stop${NC}"