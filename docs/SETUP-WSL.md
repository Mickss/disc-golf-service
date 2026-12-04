# First-time setup on Windows

This guide is for running and developing the app on Windows when you have never
used WSL before. On Linux or macOS, install Docker and go straight to
[Run the full local stack](../README.md#run-the-full-local-stack).

There are two options:

| | A. WSL2 + Docker Engine (recommended) | B. Docker Desktop |
|---|---|---|
| Good for | developing the code | just running the app and clicking around |
| Installs | Ubuntu in WSL2, Docker inside Ubuntu | one Windows installer |
| License | free | free for personal use and small companies, paid otherwise |
| Speed | fast (files and Docker in Linux) | fast if the code is cloned inside WSL, slow from `C:\` |

Both use the same `docker compose` commands from the README. Option A is the
team's standard setup (see `docs/DECISIONS.md` D1).

## Option A: WSL2 + Docker Engine

### 1. Install WSL and Ubuntu

In PowerShell **as Administrator**:

```powershell
wsl --install -d Ubuntu
```

Restart Windows when asked. After the restart an Ubuntu window opens and asks
for a Linux user name and password. They are separate from your Windows account;
the password is what `sudo` asks for.

From now on, all commands in this guide run in the Ubuntu terminal (Start menu
→ Ubuntu, or Windows Terminal → Ubuntu tab) unless they say PowerShell.

Update the system:

```sh
sudo apt update && sudo apt upgrade -y
```

### 2. Install Docker Engine

Follow the official guide for Ubuntu, section "Install using the apt
repository": <https://docs.docker.com/engine/install/ubuntu/>. Then let your user
run Docker without `sudo`:

```sh
sudo usermod -aG docker "$USER"
```

Close the Ubuntu window, open it again and check:

```sh
docker run --rm hello-world
docker compose version
```

If Docker doesn't start after a WSL restart, enable systemd (it's on by default
in recent Ubuntu images): add the following to `/etc/wsl.conf`, then run
`wsl --shutdown` in PowerShell and reopen Ubuntu.

```ini
[boot]
systemd=true
```

### 3. Install git and the GitHub CLI

```sh
sudo apt install -y git gh
git config --global user.name "Your Name"
git config --global user.email "you@example.com"
gh auth login        # GitHub.com → HTTPS → log in with a web browser
gh auth setup-git    # git push/pull uses the gh login
```

### 4. Clone the repositories

Clone into your Linux home directory, **not** under `/mnt/c/...`: files on the
Windows drive are many times slower for Docker and builds.

```sh
mkdir -p ~/code/disc-golf && cd ~/code/disc-golf
for repo in disc-golf-service disc-golf-ui axion-api-gateway axion-auth-service axion-mail-service; do
  gh repo clone "Mickss/$repo"
done
```

### 5. Run the app

```sh
cd ~/code/disc-golf/disc-golf-service
cp .env.example .env
docker compose up --build
```

The first build takes several minutes. Then open <http://localhost:5173> in your
Windows browser (WSL forwards `localhost` to Windows) and log in with an account
from the [Test data](../README.md#test-data) table. Stop with `Ctrl+C` or
`docker compose down`.

### 6. Edit the code in VS Code

1. Install [VS Code](https://code.visualstudio.com/) on Windows and its **WSL**
   extension (`ms-vscode-remote.remote-wsl`).
2. Open a project in WSL, either:
   - from the Ubuntu terminal: `cd ~/code/disc-golf && code .`, or
   - in VS Code: `F1` → **WSL: Connect to WSL**, then **File → Open Folder** →
     `/home/<you>/code/disc-golf`.
     Use this if `code .` doesn't work (for example when WSL interop is
     disabled in `/etc/wsl.conf`).

The bottom-left corner shows `WSL: Ubuntu` when VS Code runs inside WSL. The
VS Code terminal is then an Ubuntu terminal, and extensions run in Linux.

You don't need Java, Node or .NET installed: the services are built inside
Docker. A Dev Container with the full toolchain will be added later.

### Optional tweaks

- Limit WSL memory if Windows gets slow: create `C:\Users\<you>\.wslconfig`
  with `[wsl2]` and `memory=8GB`, then run `wsl --shutdown`.
- Access the Ubuntu files from Windows Explorer at `\\wsl$\Ubuntu\home\<you>`.

## Option B: Docker Desktop

1. Install [Docker Desktop](https://www.docker.com/products/docker-desktop/).
   It enables WSL2 itself; keep **Use the WSL 2 based engine** checked in
   Settings → General. Check the license terms for your use.
2. Install [Git for Windows](https://git-scm.com/download/win) (includes Git
   Bash) or use an Ubuntu WSL terminal (Option A step 1, then Docker Desktop
   → Settings → Resources → WSL integration → enable Ubuntu).
3. Clone the five repositories side by side as in Option A step 4 (with
   `git clone https://github.com/Mickss/<repo>.git` if you don't use `gh`).
   Inside WSL is faster; a Windows folder like `C:\code\disc-golf` works too.
4. Run the app from `disc-golf-service` with the same commands as Option A
   step 5 (in PowerShell use `copy .env.example .env`).

`scripts/seed-local.sh` is a bash script: run it from Git Bash or WSL, not
PowerShell.

## Troubleshooting

- **Login works, then everything is 401:** open the UI as `localhost`, not
  `127.0.0.1`. See the README section "Opening the UI via 127.0.0.1".
- **`permission denied ... docker.sock`:** you're not in the `docker` group yet;
  run the `usermod` command from step 2 and reopen the terminal.
- **Port already in use (5173 or 24001):** another program or an old stack is
  running; `docker compose down` or stop that program.
- **Broken or outdated local data:** `./scripts/seed-local.sh` resets the test
  data; `docker compose down -v` deletes the whole local database.
