#!/usr/bin/env bash
# Keeps trying to create an Always Free Ampere A1 VM until Oracle has capacity.
# Meant to run in OCI Cloud Shell (already authenticated, OCI CLI preinstalled).
# See AUTO-RETRY.md. Safe to stop and re-run: it reuses what it already created.
#
# Optional environment variables:
#   NAME=coder            instance name
#   SIZES="4:24 2:12"     OCPU:GB pairs to try, in order, every round
#   SLEEP=150             seconds between rounds
#   MAX_HOURS=72          give up after this many hours (0 = never)
#   BOOT_GB=100           boot volume size
#   PUBKEY_FILE=~/oci_coder.pub   SSH public key to install on the VM
set -uo pipefail

NAME="${NAME:-coder}"
SIZES="${SIZES:-4:24 2:12}"
SLEEP="${SLEEP:-150}"
MAX_HOURS="${MAX_HOURS:-72}"
BOOT_GB="${BOOT_GB:-100}"
PUBKEY_FILE="${PUBKEY_FILE:-$HOME/oci_coder.pub}"
SHAPE="VM.Standard.A1.Flex"
LOG_PREFIX="[retry-launch]"

say() { echo "$LOG_PREFIX $(date '+%F %T') $*"; }
die() { say "ERROR: $*"; exit 1; }
clean() { local v="${1:-}"; [ "$v" = "null" ] && v=""; printf '%s' "$v"; }

command -v oci >/dev/null || die "OCI CLI not found. Run this in OCI Cloud Shell (top-right >_ icon in the console)."
[ -s "$PUBKEY_FILE" ] || die "SSH public key file not found: $PUBKEY_FILE (see AUTO-RETRY.md step 2)"

TENANCY="${OCI_TENANCY:-$(sed -n 's/^tenancy *= *//p' "$HOME/.oci/config" 2>/dev/null | head -1)}"
[ -n "$TENANCY" ] || die "Cannot determine tenancy OCID. Set TENANCY=ocid1.tenancy... and re-run."
C="$TENANCY"   # root compartment, same as the console wizard used

AD="$(clean "$(oci iam availability-domain list --compartment-id "$C" --query 'data[0].name' --raw-output 2>/dev/null)")"
[ -n "$AD" ] || die "Could not read availability domain. Is the region set to India West (Mumbai)?"
say "Tenancy ok. Availability domain: $AD"

# Already have a live instance with this name? Then there is nothing to do.
EXISTING="$(clean "$(oci compute instance list --compartment-id "$C" --display-name "$NAME" \
  --query "data[?\"lifecycle-state\"!='TERMINATED' && \"lifecycle-state\"!='TERMINATING'] | [0].id" --raw-output 2>/dev/null)")"
if [ -n "$EXISTING" ]; then
  say "An instance named '$NAME' already exists: $EXISTING"
  IP="$(clean "$(oci compute instance list-vnics --instance-id "$EXISTING" --query 'data[0]."public-ip"' --raw-output 2>/dev/null)")"
  say "Public IP: ${IP:-none yet}"
  exit 0
fi

# ---------- network (created once, reused on re-runs) ----------
say "Checking network..."
VCN="$(clean "$(oci network vcn list --compartment-id "$C" --display-name coder-vcn --lifecycle-state AVAILABLE --query 'data[0].id' --raw-output 2>/dev/null)")"
if [ -z "$VCN" ]; then
  say "Creating VCN coder-vcn"
  VCN="$(oci network vcn create --compartment-id "$C" --cidr-block 10.0.0.0/16 --display-name coder-vcn \
        --dns-label codervcn --wait-for-state AVAILABLE --query 'data.id' --raw-output)" || die "VCN creation failed"
fi

IGW="$(clean "$(oci network internet-gateway list --compartment-id "$C" --vcn-id "$VCN" --query 'data[0].id' --raw-output 2>/dev/null)")"
if [ -z "$IGW" ]; then
  say "Creating internet gateway"
  IGW="$(oci network internet-gateway create --compartment-id "$C" --vcn-id "$VCN" --is-enabled true \
        --display-name coder-igw --wait-for-state AVAILABLE --query 'data.id' --raw-output)" || die "Internet gateway creation failed"
fi

RT="$(oci network vcn get --vcn-id "$VCN" --query 'data."default-route-table-id"' --raw-output)"
SL="$(oci network vcn get --vcn-id "$VCN" --query 'data."default-security-list-id"' --raw-output)"

say "Setting route to the internet and firewall rules (22, 80, 443)"
oci network route-table update --rt-id "$RT" --force \
  --route-rules "[{\"destination\":\"0.0.0.0/0\",\"destinationType\":\"CIDR_BLOCK\",\"networkEntityId\":\"$IGW\"}]" >/dev/null \
  || die "Route table update failed"

INGRESS='[
 {"protocol":"6","source":"0.0.0.0/0","isStateless":false,"tcpOptions":{"destinationPortRange":{"min":22,"max":22}}},
 {"protocol":"6","source":"0.0.0.0/0","isStateless":false,"tcpOptions":{"destinationPortRange":{"min":80,"max":80}}},
 {"protocol":"6","source":"0.0.0.0/0","isStateless":false,"tcpOptions":{"destinationPortRange":{"min":443,"max":443}}},
 {"protocol":"1","source":"0.0.0.0/0","isStateless":false,"icmpOptions":{"type":3,"code":4}}
]'
EGRESS='[{"destination":"0.0.0.0/0","protocol":"all","isStateless":false}]'
oci network security-list update --security-list-id "$SL" --force \
  --ingress-security-rules "$INGRESS" --egress-security-rules "$EGRESS" >/dev/null \
  || die "Security list update failed"

SUBNET="$(clean "$(oci network subnet list --compartment-id "$C" --vcn-id "$VCN" --display-name coder-subnet --lifecycle-state AVAILABLE --query 'data[0].id' --raw-output 2>/dev/null)")"
if [ -z "$SUBNET" ]; then
  say "Creating public subnet coder-subnet"
  SUBNET="$(oci network subnet create --compartment-id "$C" --vcn-id "$VCN" --cidr-block 10.0.0.0/24 \
        --display-name coder-subnet --dns-label codersub --prohibit-public-ip-on-vnic false \
        --route-table-id "$RT" --security-list-ids "[\"$SL\"]" --wait-for-state AVAILABLE \
        --query 'data.id' --raw-output)" || die "Subnet creation failed"
fi
say "Network ready."

# ---------- image ----------
IMAGE="$(clean "$(oci compute image list --compartment-id "$C" --operating-system "Canonical Ubuntu" \
  --operating-system-version "24.04" --shape "$SHAPE" --sort-by TIMECREATED --sort-order DESC \
  --query 'data[0].id' --raw-output 2>/dev/null)")"
[ -n "$IMAGE" ] || die "Could not find a Canonical Ubuntu 24.04 image for $SHAPE"
say "Image: $IMAGE"

# ---------- launch loop ----------
START=$(date +%s)
ROUND=0
UNKNOWN=0
ERRF="$(mktemp)"
trap 'rm -f "$ERRF"' EXIT

while :; do
  ROUND=$((ROUND + 1))
  for SIZE in $SIZES; do
    OCPU="${SIZE%%:*}"; MEM="${SIZE##*:}"
    say "Round $ROUND: trying $OCPU OCPU / $MEM GB ..."
    INSTANCE="$(oci compute instance launch \
        --compartment-id "$C" --availability-domain "$AD" --display-name "$NAME" \
        --shape "$SHAPE" --shape-config "{\"ocpus\":$OCPU,\"memoryInGBs\":$MEM}" \
        --image-id "$IMAGE" --subnet-id "$SUBNET" --assign-public-ip true \
        --boot-volume-size-in-gbs "$BOOT_GB" --ssh-authorized-keys-file "$PUBKEY_FILE" \
        --query 'data.id' --raw-output 2>"$ERRF")"
    RC=$?
    if [ $RC -eq 0 ] && [ -n "$(clean "$INSTANCE")" ]; then
      say "SUCCESS: instance created: $INSTANCE ($OCPU OCPU / $MEM GB)"
      say "Waiting for it to start and get a public IP..."
      for i in $(seq 1 40); do
        STATE="$(clean "$(oci compute instance get --instance-id "$INSTANCE" --query 'data."lifecycle-state"' --raw-output 2>/dev/null)")"
        IP="$(clean "$(oci compute instance list-vnics --instance-id "$INSTANCE" --query 'data[0]."public-ip"' --raw-output 2>/dev/null)")"
        [ "$STATE" = "RUNNING" ] && [ -n "$IP" ] && break
        sleep 10
      done
      say "State: ${STATE:-unknown}   Public IP: ${IP:-not yet assigned (check the console)}"
      say "Next: connect with  ssh -i <your private key> ubuntu@${IP:-<PUBLIC-IP>}  (see DEPLOY.md)"
      exit 0
    fi

    ERR="$(cat "$ERRF")"
    if   echo "$ERR" | grep -qiE 'out of (host )?capacity'; then
      say "  no capacity for $OCPU/$MEM"
    elif echo "$ERR" | grep -qiE 'TooManyRequests|"status": 429'; then
      say "  rate limited by Oracle; backing off for 5 minutes"
      sleep 300
    elif echo "$ERR" | grep -qiE 'LimitExceeded|QuotaExceeded'; then
      say "  Oracle says a limit/quota is exceeded:"; echo "$ERR" | tail -5
      die "Not a capacity problem. Check Governance > Limits, or whether a VM already exists."
    elif echo "$ERR" | grep -qiE 'NotAuthenticated|NotAuthorized|InvalidParameter'; then
      echo "$ERR" | tail -8
      die "Authentication or parameter error: stopping so you can fix it."
    else
      UNKNOWN=$((UNKNOWN + 1))
      say "  unexpected error ($UNKNOWN/5):"; echo "$ERR" | tail -5
      [ "$UNKNOWN" -ge 5 ] && die "Too many unexpected errors, stopping."
    fi
  done

  if [ "$MAX_HOURS" -gt 0 ] && [ $(( $(date +%s) - START )) -ge $(( MAX_HOURS * 3600 )) ]; then
    die "Gave up after $MAX_HOURS hours without capacity."
  fi
  JITTER=$(( RANDOM % 30 ))
  say "Round $ROUND finished with no capacity. Sleeping $((SLEEP + JITTER))s."
  sleep $((SLEEP + JITTER))
done
