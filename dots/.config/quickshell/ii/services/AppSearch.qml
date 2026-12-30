pragma Singleton

import qs.modules.common
import qs.modules.common.functions
import Quickshell

/**
 * - Eases fuzzy searching for applications by name
 * - Guesses icon name for window class name
 */
Singleton {
    id: root
    property bool sloppySearch: Config.options?.search.sloppy ?? false
    property real scoreThreshold: 0.2
    property var substitutions: ({
        "code-url-handler": "visual-studio-code",
        "Code": "visual-studio-code",
        "gnome-tweaks": "org.gnome.tweaks",
        "pavucontrol-qt": "multimedia-volume-control",
        "pavucontrol": "multimedia-volume-control",
        "wps": "wps-office2019-kprometheus",
        "wpsoffice": "wps-office2019-kprometheus",
        "footclient": "foot",
        "elecwhat": "whatsapp",
    })
    property var regexSubstitutions: [
        {
            "regex": /^steam_app_(\d+)$/,
            "replace": "steam_icon_$1"
        },
        {
            "regex": /Minecraft.*/,
            "replace": "minecraft"
        },
        {
            "regex": /.*polkit.*/,
            "replace": "system-lock-screen"
        },
        {
            "regex": /gcr.prompter/,
            "replace": "system-lock-screen"
        }
    ]

    // Deduped list to fix double icons
    readonly property list<DesktopEntry> list: Array.from(DesktopEntries.applications.values)
        .filter((app, index, self) => 
            index === self.findIndex((t) => (
                t.id === app.id
            ))
    )
    
    readonly property var preppedNames: list.map(a => ({
        name: Fuzzy.prepare(`${a.name} `),
        entry: a
    }))

    readonly property var preppedIcons: list.map(a => ({
        name: Fuzzy.prepare(`${a.icon} `),
        entry: a
    }))

    function fuzzyQuery(search: string): var { // Idk why list<DesktopEntry> doesn't work
        if (root.sloppySearch) {
            const results = list.map(obj => ({
                entry: obj,
                score: Levendist.computeScore(obj.name.toLowerCase(), search.toLowerCase())
            })).filter(item => item.score > root.scoreThreshold)
                .sort((a, b) => b.score - a.score)
            return results
                .map(item => item.entry)
        }

        return Fuzzy.go(search, preppedNames, {
            all: true,
            key: "name"
        }).map(r => {
            return r.obj.entry
        });
    }
    function listAllSorted() {
        return [...list].sort((a, b) => a.name.localeCompare(b.name));
    }

    function iconExists(iconName) {
        if (!iconName || iconName.length == 0) return false;
        return (Quickshell.iconPath(iconName, true).length > 0) 
            && !iconName.includes("image-missing");
    }

    function resolveSubstitution(key) {
        if (!key) return "";
        const sub = substitutions[key] || substitutions[key.toLowerCase()];
        return iconExists(sub) ? sub : "";
    }

    function getReverseDomainNameAppName(str) {
        return str.split('.').slice(-1)[0]
    }

    function getKebabNormalizedAppName(str) {
        return str.toLowerCase().replace(/\s+/g, "-");
    }

    function getUndescoreToKebabAppName(str) {
        return str.toLowerCase().replace(/_/g, "-");
    }

    function guessIcon(str) {
        if (!str || str.length == 0) return "image-missing";

        const lowercased = str.toLowerCase();

        // Normal substitutions first
        const directSub = resolveSubstitution(str);
        if (directSub) return directSub;

        // Quickshell's desktop entry lookup
        const entry = DesktopEntries.byId(str) || DesktopEntries.byId(lowercased);
        if (entry) {
            const entrySub = resolveSubstitution(entry.id) || resolveSubstitution(entry.icon);
            if (entrySub) return entrySub;
            if (iconExists(entry.icon)) return entry.icon;
        }

        // Exact StartupWMClass match (handles JetBrains IDEs, Electron, Java, and Flatpak apps
        // whose window class differs from their .desktop filename, e.g. jetbrains-studio -> android-studio)
        const wmClassEntry = root.list.find(e => e.startupClass && e.startupClass.toLowerCase() === lowercased);
        if (wmClassEntry) {
            const wmSub = resolveSubstitution(wmClassEntry.id) || resolveSubstitution(wmClassEntry.icon);
            if (wmSub) return wmSub;
            if (iconExists(wmClassEntry.icon)) return wmClassEntry.icon;
        }

        // Regex substitutions
        for (let i = 0; i < regexSubstitutions.length; i++) {
            const substitution = regexSubstitutions[i];
            const replacedName = str.replace(
                substitution.regex,
                substitution.replace,
            );
            if (replacedName != str) return replacedName;
        }

        // Icon exists -> return as is
        if (iconExists(str)) return str;


        // Simple guesses
        if (iconExists(lowercased)) return lowercased;

        const reverseDomainNameAppName = getReverseDomainNameAppName(str);
        if (iconExists(reverseDomainNameAppName)) return reverseDomainNameAppName;

        const lowercasedDomainNameAppName = reverseDomainNameAppName.toLowerCase();
        if (iconExists(lowercasedDomainNameAppName)) return lowercasedDomainNameAppName;

        const kebabNormalizedGuess = getKebabNormalizedAppName(str);
        if (iconExists(kebabNormalizedGuess)) return kebabNormalizedGuess;

        const undescoreToKebabGuess = getUndescoreToKebabAppName(str);
        if (iconExists(undescoreToKebabGuess)) return undescoreToKebabGuess;

        // Quickshell's heuristic desktop entry lookup (before fuzzy search to avoid wrong substring matches)
        const heuristicEntry = DesktopEntries.heuristicLookup(str);
        if (heuristicEntry) {
            const heuristicSub = resolveSubstitution(heuristicEntry.id) || resolveSubstitution(heuristicEntry.icon);
            if (heuristicSub) return heuristicSub;
            if (iconExists(heuristicEntry.icon)) return heuristicEntry.icon;
        }

        // Search in desktop entries (fuzzy fallback, only if strong enough)
        const iconSearchResults = Fuzzy.go(str, preppedIcons, {
            all: false,
            threshold: -500,
            key: "name"
        }).map(r => {
            return r.obj.entry
        });
        if (iconSearchResults.length > 0) {
            const guess = iconSearchResults[0].icon
            if (iconExists(guess)) return guess;
        }

        const nameSearchResults = Fuzzy.go(str, preppedNames, {
            all: false,
            threshold: -500,
            key: "name"
        }).map(r => r.obj.entry);
        if (nameSearchResults.length > 0) {
            const guess = nameSearchResults[0].icon
            if (iconExists(guess)) return guess;
        }

        // Give up
        return "application-x-executable";
    }
}
