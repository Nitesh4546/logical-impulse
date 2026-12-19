var categories = [
    {
        name: "Files & Search",
        commands: [
            { cmd: "ls -lah", desc: "List all files with human sizes" },
            { cmd: "rg -n \"pattern\" .", desc: "Search text recursively with line numbers" },
            { cmd: "fd -H \"name\"", desc: "Fast find including hidden files" },
            { cmd: "du -sh *", desc: "Show size of each item in current dir" },
            { cmd: "ln -s target link", desc: "Create a symbolic link" },
            { cmd: "chmod +x script.sh", desc: "Make file executable" },
            { cmd: "chown -R user:group dir", desc: "Change ownership recursively" },
            { cmd: "tar -xzf archive.tar.gz", desc: "Extract gzipped tar archive" }
        ]
    },
    {
        name: "System & Processes",
        commands: [
            { cmd: "ps aux | grep name", desc: "Find running processes by name" },
            { cmd: "pkill -f pattern", desc: "Kill processes matching pattern" },
            { cmd: "systemctl --user status svc", desc: "Check user systemd service status" },
            { cmd: "journalctl -xeu svc", desc: "View recent service logs" },
            { cmd: "free -h", desc: "Show RAM and swap usage" },
            { cmd: "df -h", desc: "Show disk filesystem usage" },
            { cmd: "lsblk -f", desc: "List block devices and filesystems" },
            { cmd: "uptime -p", desc: "Show system uptime" }
        ]
    },
    {
        name: "Networking",
        commands: [
            { cmd: "ip -br a", desc: "Show network interfaces and IPs" },
            { cmd: "ss -tulpn", desc: "List listening TCP/UDP ports" },
            { cmd: "nmcli d wifi list", desc: "Scan available Wi-Fi networks" },
            { cmd: "curl -fsSL url", desc: "Fetch URL cleanly (fail on HTTP error)" },
            { cmd: "ping -c 4 1.1.1.1", desc: "Test network connectivity" },
            { cmd: "dig +short domain", desc: "Query DNS records" },
            { cmd: "ssh user@host", desc: "Connect via SSH" },
            { cmd: "scp file user@host:/path", desc: "Copy file over SSH" }
        ]
    },
    {
        name: "Arch & Pacman",
        commands: [
            { cmd: "sudo pacman -Syu", desc: "Full system update" },
            { cmd: "sudo pacman -S pkg", desc: "Install package" },
            { cmd: "sudo pacman -Rns pkg", desc: "Remove package and unused deps" },
            { cmd: "pacman -Qs query", desc: "Search installed packages" },
            { cmd: "pacman -Ql pkg", desc: "List files owned by package" },
            { cmd: "pacman -Qo /path/file", desc: "Find which package owns a file" },
            { cmd: "pacman -Qdtq", desc: "List orphaned packages" },
            { cmd: "yay -S pkg", desc: "Install AUR or repo package" }
        ]
    },
    {
        name: "Git & Text",
        commands: [
            { cmd: "git status -sb", desc: "Short branch and file status" },
            { cmd: "git diff", desc: "Show unstaged changes" },
            { cmd: "git log --oneline -15", desc: "Compact recent commit history" },
            { cmd: "git switch -c branch", desc: "Create and switch to branch" },
            { cmd: "jq '.' file.json", desc: "Pretty-print or query JSON" },
            { cmd: "sed -i 's/old/new/g' f", desc: "Replace text in-place" },
            { cmd: "awk '{print $1}' f", desc: "Print first whitespace column" },
            { cmd: "wc -l file", desc: "Count lines in file" }
        ]
    },
    {
        name: "Wayland & Hyprland",
        commands: [
            { cmd: "hyprctl clients", desc: "List open windows and classes" },
            { cmd: "hyprctl monitors", desc: "List monitors and resolutions" },
            { cmd: "hyprctl activewindow", desc: "Inspect focused window" },
            { cmd: "qs -c ii ipc show", desc: "List Quickshell IPC targets" },
            { cmd: "wl-copy < file", desc: "Copy file contents to clipboard" },
            { cmd: "wl-paste", desc: "Print clipboard contents" },
            { cmd: "grim -g \"$(slurp)\" out.png", desc: "Capture selected region screenshot" },
            { cmd: "wev", desc: "Inspect Wayland keycodes and events" }
        ]
    }
];
