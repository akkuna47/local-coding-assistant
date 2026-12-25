# Auto-retry: get the free Oracle VM when capacity appears

`retry-launch.sh` runs in **OCI Cloud Shell** (a terminal inside the Oracle console, already signed in as you, so no API key is needed). It:

1. Creates a network once (VCN, internet gateway, route, firewall ports 22/80/443, public subnet).
2. Tries to launch the `coder` VM (Ubuntu 24.04, Ampere A1) every few minutes, **4 cores / 24 GB first, then 2 cores / 12 GB**, with a public IP and 100 GB disk.
3. Stops on success and prints the public IP.

It only creates Always Free-eligible resources. If a VM named `coder` already exists, it does nothing.

## Steps

### 1. Open Cloud Shell
Sign in at https://cloud.oracle.com, check the region is **India West (Mumbai)**, then click the **>_ Developer tools** icon at the top right and choose **Cloud Shell**. Wait for the prompt.

### 2. Save your SSH public key
This is the *public* half of the key already generated on your laptop (safe to paste). Run this in Cloud Shell:

```bash
cat > ~/oci_coder.pub <<'EOF'
ssh-ed25519 AAAA...your-own-public-key... oci-coder
EOF
```

### 3. Upload the script
In Cloud Shell click the **gear/menu icon (top-left of the Cloud Shell window) > Upload**, and choose
`archive\oracle-cloud\auto-retry\retry-launch.sh`.

### 4. Start it

```bash
chmod +x retry-launch.sh
nohup ./retry-launch.sh > retry.log 2>&1 &
tail -f retry.log
```

You will see lines like `Round 3: trying 4 OCPU / 24 GB ... no capacity`. Press `Ctrl+C` to stop *watching* (the script keeps running in the background).

### 5. Keep Cloud Shell alive
- Keep the Cloud Shell browser tab open. Cloud Shell disconnects after a period of inactivity, which can stop the script.
- If it stops, reopen Cloud Shell and run `nohup ./retry-launch.sh > retry.log 2>&1 &` again. It reuses the network it already created.
- Check progress any time: `tail -20 retry.log`
- Check it is running: `pgrep -af retry-launch`
- Stop it: `pkill -f retry-launch`

### 6. When it succeeds
The log ends with `SUCCESS ... Public IP: x.x.x.x`. Then follow **DEPLOY.md** from step 3 (upload `oci-deploy` and run `setup.sh`). Use the key on your laptop:

```powershell
scp -i "$HOME\.ssh\oci_coder" -r "archive\oracle-cloud" ubuntu@<PUBLIC-IP>:~/
ssh -i "$HOME\.ssh\oci_coder" ubuntu@<PUBLIC-IP>
```

If you got the 2-core/12 GB size, run setup with `INSTALL_14B=0 bash setup.sh`.

## Settings you can change (put before the command)

```bash
SLEEP=300 MAX_HOURS=168 SIZES="4:24" nohup ./retry-launch.sh > retry.log 2>&1 &
```

| Variable | Default | Meaning |
|---|---|---|
| `SIZES` | `4:24 2:12` | OCPU:GB pairs tried each round. Use `"4:24"` to insist on the big size |
| `SLEEP` | `150` | Seconds between rounds (plus up to 30 s random jitter) |
| `MAX_HOURS` | `72` | Give up after this long. `0` = never |
| `BOOT_GB` | `100` | Boot disk size (free tier allows 200 GB total) |
| `NAME` | `coder` | VM name |

## Things to know
- Oracle may rate-limit rapid requests. The script backs off 5 minutes if it sees that. Don't set `SLEEP` below about 60.
- A successful 2-core VM can be resized later in the console (Instance > More actions > Edit shape) if you want 4 cores when you have the quota.
- The script does not touch other resources in your account. It creates: `coder-vcn`, `coder-igw`, `coder-subnet`, and the `coder` instance. It also overwrites the *default* route table and security list of `coder-vcn` only.
- If something other than capacity goes wrong (limit exceeded, authentication, bad parameter), it stops and shows the error instead of looping.
- Always Free instances can be reclaimed by Oracle if idle for a long time. Using the assistant regularly helps.
- This was tested against a simulated `oci` command only. The first real run may need small fixes. Paste any error from `retry.log` and I'll fix it.
