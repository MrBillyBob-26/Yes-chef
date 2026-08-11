# Auto-saving Yes, Chef to GitHub

Three steps: make the repo, connect it to GitHub, then turn on autosave.
All commands run in Terminal, from the folder holding `yes-chef.html`.

---

## 1. Make the repo

```bash
cd ~/path/to/your/yes-chef-folder     # wherever yes-chef.html lives
git init
```

Before the first commit, decide what to do about **big files** — this matters,
see the warning at the bottom. Create a `.gitignore`:

```bash
cat > .gitignore <<'EOF'
.DS_Store
.autosave.log
node_modules/
*.stl
EOF
```

Then:

```bash
git add -A
git commit -m "Yes, Chef — first commit"
```

## 2. Connect it to GitHub

Easiest way, using GitHub's own CLI:

```bash
brew install gh          # skip if you already have it
gh auth login            # pick GitHub.com → HTTPS → log in with a browser
gh repo create yes-chef --private --source=. --remote=origin --push
```

That creates the repo, adds it as `origin`, and pushes. Swap `--private` for
`--public` if you want it visible.

*No Homebrew?* Create an empty repo on github.com, then:

```bash
git remote add origin https://github.com/YOUR-NAME/yes-chef.git
git branch -M main
git push -u origin main
```

## 3. Turn on autosave

```bash
chmod +x git-autosave.sh
./git-autosave.sh
```

It checks every 90 seconds, commits only when something changed, waits for the
folder to stop changing first, then pushes. Leave it running in a Terminal tab.
`Ctrl-C` stops it.

One-off save without watching:

```bash
./git-autosave.sh --once
```

Check more often:

```bash
INTERVAL=30 ./git-autosave.sh
```

## 4. Optional: run it automatically at login

So you never have to remember. Edit the two paths, then:

```bash
mkdir -p ~/Library/LaunchAgents
cat > ~/Library/LaunchAgents/com.yeschef.autosave.plist <<'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
  "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key>              <string>com.yeschef.autosave</string>
  <key>ProgramArguments</key>
  <array>
    <string>/bin/bash</string>
    <string>/Users/YOUR-NAME/path/to/yes-chef/git-autosave.sh</string>
  </array>
  <key>WorkingDirectory</key>   <string>/Users/YOUR-NAME/path/to/yes-chef</string>
  <key>RunAtLoad</key>          <true/>
  <key>KeepAlive</key>          <true/>
  <key>StandardOutPath</key>    <string>/tmp/yeschef-autosave.out</string>
  <key>StandardErrorPath</key>  <string>/tmp/yeschef-autosave.err</string>
</dict>
</plist>
EOF

launchctl load ~/Library/LaunchAgents/com.yeschef.autosave.plist
```

Turn it off again:

```bash
launchctl unload ~/Library/LaunchAgents/com.yeschef.autosave.plist
```

---

## The big-file warning — read this before your first push

GitHub **warns** above 50 MB per file and **hard-blocks** above 100 MB. Worse,
a big file committed once stays in history forever, even if you delete it
later. Your source assets:

| file | size | what to do |
|---|---|---|
| `yes-chef.html` | ~1.1 MB | fine, commit normally |
| `old_kitchen_set.glb` | 6.6 MB | fine, or use LFS |
| `截屏8.stl` | **70 MB** | **do not commit it** — it's in the `.gitignore` above |

The STL is already baked into the HTML as a compressed payload, so the game
doesn't need it. Keep the original in Dropbox/iCloud, not in git.

If you *do* want the source assets versioned, use Git LFS — it stores big
binaries outside the repo history:

```bash
brew install git-lfs
git lfs install
git lfs track "*.stl" "*.glb" "*.png"
git add .gitattributes
```

Do this **before** committing them. Adding LFS afterwards doesn't retroactively
shrink history.

---

## A note on how this repo will grow

`yes-chef.html` is one file that changes as a whole, and about 900 KB of it is
base64 texture and mesh data. That's fine: those payloads barely change between
commits, so git's delta compression handles them well. It's the *code* around
them that changes, and that's small.

If you ever want to see how big it's got:

```bash
du -sh .git
git count-objects -vH
```

## Useful afterwards

```bash
git log --oneline                    # every autosave, newest first
git diff HEAD~1 -- yes-chef.html     # what changed since the last save
git checkout HEAD~5 -- yes-chef.html # roll the game back five saves
gh repo view --web                   # open the repo in a browser
```
