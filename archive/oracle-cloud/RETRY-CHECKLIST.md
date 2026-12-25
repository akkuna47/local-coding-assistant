# Retry checklist: create the Oracle VM

Last attempt (2026-12-24): "Out of capacity" for VM.Standard.A1.Flex in Mumbai (AD-1) at 4 cores/24 GB and 2 cores/12 GB, with fault domains FD-1, FD-2, FD-3 and "no preference". Nothing was created.

## Best times to retry
Early morning (India time) and weekends. Try again every day or two.

## Settings used (Compute > Instances > Create instance)
| Setting | Value |
|---|---|
| Name | coder |
| Image | Canonical Ubuntu 24.04 (not "Minimal") |
| Shape | Ampere > VM.Standard.A1.Flex. Try 4 OCPU / 24 GB first, then 2 OCPU / 12 GB |
| Fault domain | Placement > Advanced options. Try "none", then FD-1, FD-2, FD-3 |
| Networking | Create new virtual cloud network + new public subnet (account had none) |
| SSH key | Paste public key from `$HOME\.ssh\oci_coder.pub` (private key stays on the laptop) |
| Boot volume | Custom size 100 GB |

## Known quirk
The "Automatically assign public IPv4 address" toggle was greyed out and the review page said "Public IPv4 address: No".
After the VM is created, attach a free ephemeral public IP to its VNIC (Instance > Attached VNICs > primary VNIC > IPv4 Addresses > Edit > Ephemeral public IP).

## After the VM exists
1. Open ports 80 and 443 in the subnet's security list (DEPLOY.md, step 2).
2. Upload this folder and run setup.sh (DEPLOY.md, steps 3-4).
   With 12 GB RAM use: `INSTALL_14B=0 bash setup.sh`.
   The upload command uses the key: `scp -i $HOME\.ssh\oci_coder -r <oci-deploy folder> ubuntu@<PUBLIC-IP>:~/`

## Option if capacity never returns
Upgrade to Pay As You Go (needs a payment card; Always Free resources stay free, but non-free use is billed). Your decision only.
