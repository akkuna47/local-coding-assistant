# Host the Coding Assistant on Oracle Cloud Always Free (Mumbai)

**Result:** a private HTTPS URL (login required) where you type a requirement and get code files back (copy, download one file, or download all as a `.zip`). The model runs on your own free VM using Ollama.

```
Your browser --HTTPS + login--> Caddy (ports 80/443) --> web app (127.0.0.1:8000) --> Ollama (127.0.0.1:11434)
```

Only Caddy is reachable from the internet. Ollama and the app listen on the VM's localhost only.

## What's in this folder

| File | Purpose |
|---|---|
| `app/server.py` | Web app and API (Python standard library only). Auto-picks 7B or 14B per request |
| `app/index.html` | The chat page |
| `setup.sh` | Installs and configures everything on the VM |
| `DEPLOY.md` | This guide |

No passwords or keys are stored in any of these files. You choose the password during setup.

## Expectations (please read)

- **Free tier has no GPU.** The VM is a 4-core ARM CPU with 24 GB RAM. Expect roughly **2-5 words/second on the 7B model and about 1-3 on the 14B**. A long answer can take several minutes. The first request after idle is slower because the model must load.
- **One request at a time.** If a second one arrives while busy, the page shows "Busy".
- Use **New chat** for each new task. Long chats get slower.
- `inkling-2-mini` (19 GB) is **not** included. It doesn't fit comfortably in 24 GB RAM on a CPU.
- The web version does **not** run or test code on the server (running arbitrary generated code on an internet-facing VM is risky). Download the files and run or test them on your own machine.
- Cost: the Always Free shapes and storage used here stay at $0. **Do not click "Upgrade to Pay As You Go"** unless you intend to.
- Oracle can **reclaim Always Free compute instances that sit idle** for a long period (low CPU use over about 7 days). Check Oracle's current Always Free policy. If it stops, start it again from the console. Using the assistant regularly helps.

---

## Step 1: Create the VM

1. Sign in at https://cloud.oracle.com and make sure the region (top right) is **India West (Mumbai)**.
2. Menu (top left) -> **Compute** -> **Instances** -> **Create instance**.
3. **Name:** `coder`.
4. **Image:** *Change image* -> **Ubuntu** -> **Canonical Ubuntu 24.04** (the aarch64/ARM build). Select it.
5. **Shape:** *Change shape* -> **Ampere** -> **VM.Standard.A1.Flex** -> set **4 OCPUs** and **24 GB memory**. It should show the *Always Free-eligible* label.
   - If creation fails with **"Out of host capacity"**, Ampere capacity in Mumbai is full right now. Retry later (mornings and weekends often work), or try 2 OCPUs / 12 GB (use `INSTALL_14B=0` in Step 4), or pick another availability domain if one is offered.
6. **Networking:** keep the default VCN and public subnet. Make sure **Assign a public IPv4 address** is on.
7. **SSH keys:** choose **Generate a key pair for me** and **download the private key** (and the public key). Keep the private key safe; Oracle can't re-issue it.
8. **Boot volume:** tick *Specify a custom boot volume size* and set **100 GB** (Always Free allows up to 200 GB in total). Models need about 15 GB, so the default 47 GB would also work but is tight.
9. Click **Create**. Wait until the state is **Running**, then copy the **Public IP address**.

## Step 2: Allow web traffic in Oracle's network

1. On the instance page, click the **Subnet** link, then the **Default Security List**.
2. **Add Ingress Rules** (twice):
   - Source CIDR `0.0.0.0/0`, IP Protocol **TCP**, Destination Port **443**
   - Source CIDR `0.0.0.0/0`, IP Protocol **TCP**, Destination Port **80** (needed once for the free HTTPS certificate)
3. Optional but recommended: edit the existing **port 22 (SSH)** rule so the source is **your own public IP /32** instead of `0.0.0.0/0`.

## Step 3: Upload this folder

On your Windows laptop, in PowerShell (replace the key path and IP):

```powershell
icacls "C:\path\to\ssh-key.key" /inheritance:r /grant:r "$($env:USERNAME):R"
scp -i "C:\path\to\ssh-key.key" -r "archive\oracle-cloud" ubuntu@<PUBLIC-IP>:~/
```

The first line makes the key file readable only by you (SSH refuses keys that are too open). Type `yes` when asked about the host fingerprint.

## Step 4: Run the setup

```powershell
ssh -i "C:\path\to\ssh-key.key" ubuntu@<PUBLIC-IP>
```

Then, on the VM:

```bash
cd ~/oci-deploy
bash setup.sh
```

- It downloads models (about 14 GB). This takes a while. If your connection drops, run `bash setup.sh` again. It is safe to repeat.
- It asks you for a **username** and a **long password** (12+ characters, use 16+). This is what protects your assistant: nobody can reach the model without it.
- It prints your URL when done, in the form `https://<ip-with-dashes>.sslip.io`.

Options (put before the command):

```bash
INSTALL_14B=0 bash setup.sh              # 7B only (smaller, faster, weaker)
DOMAIN=code.yourdomain.com bash setup.sh # your own domain (A record must point to the VM's IP first)
```

## Step 5: Use it

Open the URL, log in, and describe what you want. Leave the model on **Auto** and it picks per request:

- Quick, small tasks -> `qwen2.5-coder:7b`
- Complex work (refactors, bugs, multi-file apps, databases, long requests) -> `qwen2.5-coder:14b`

You can also pick one from the dropdown.

---

## Keeping it healthy

| Task | Command (on the VM) |
|---|---|
| Check services | `systemctl is-active ollama coder-web caddy` |
| App logs | `journalctl -u coder-web -n 50 --no-pager` |
| Caddy / certificate logs | `journalctl -u caddy -n 50 --no-pager` |
| Restart the app | `sudo systemctl restart coder-web` |
| Change the password | re-run `bash setup.sh` (it asks for a new one; model downloads are skipped if present) |
| Update a model | `ollama pull qwen2.5-coder:7b` |
| Update the VM | `sudo apt update && sudo apt upgrade -y` |
| Add another model | `ollama pull <name>`. It appears in the dropdown. Keep it small enough for 24 GB RAM |

## Troubleshooting

| Symptom | Fix |
|---|---|
| URL doesn't load / times out | Step 2 rules missing, or the VM isn't running. Check both ports 80 and 443 |
| Certificate error | Port 80 must be open to the internet for the first certificate. Check `journalctl -u caddy` |
| Page loads but replies fail with "Ollama is not reachable" | `sudo systemctl restart ollama`, then check `journalctl -u ollama -n 50` |
| "Busy with another request" | Wait for the current answer to finish, or click **Stop** |
| Very slow | Expected on CPU. Use the 7B model, shorter prompts, and **New chat** per task |
| Login box keeps reappearing | Wrong username/password. Re-run `bash setup.sh` to reset |
| `scp`/`ssh` "permissions are too open" | Re-run the `icacls` command in Step 3 |

## Security notes

- Use a long, unique password. The login is the only barrier, and there is no lockout after failed attempts.
- Don't open ports 11434 or 8000 in Oracle's security list. Those are internal.
- Keep the SSH private key off shared drives, and restrict port 22 to your IP (Step 2.3).
- Don't paste secrets, customer data, or confidential company code into it unless your company policy allows hosting it on a personal cloud account.
- Check with your company that hosting this on a personal Oracle account fits their policy.
