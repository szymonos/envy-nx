"""
Find the review skills (second-opinion, address-pr-review, bootstrap-review).

They are installed per user, not vendored here: as the `toolsmith-review`
plugin in Claude Code or Copilot CLI, or linked into ``~/.claude/skills``.
release.py and the /review skill's review.py both import this module.
"""

from __future__ import annotations

import json
import os
from pathlib import Path

PLUGIN = "toolsmith-review"


def _read_json(path: Path) -> dict:
    """The JSON object in ``path``, or an empty dict when it is missing or malformed."""
    try:
        data = json.loads(path.read_text())
    except (OSError, ValueError):
        return {}
    return data if isinstance(data, dict) else {}


def _claude_plugin(home: Path) -> Path | None:
    """The plugin folder Claude Code reads the skills from."""
    plugins = home / ".claude/plugins"
    installed = _read_json(plugins / "installed_plugins.json").get("plugins")
    if not isinstance(installed, dict):
        return None
    for key, entries in installed.items():
        if not key.startswith(f"{PLUGIN}@") or not isinstance(entries, list):
            continue
        try:
            entry = entries[0]
            market = _read_json(plugins / "known_marketplaces.json")[
                key.split("@", 1)[1]
            ]
            # A directory marketplace is read in place: installPath is then a
            # snapshot taken at install time, stale after any pull. Never glob
            # the cache either: its path carries a version hash, and older
            # versions stay beside the current one. Without the marketplace
            # record the two cannot be told apart, so there is no plugin.
            source = market["source"]["source"]
            if source == "directory":
                return (
                    Path(market["installLocation"])
                    / entry["entryDeclarations"]["relativeSource"]
                )
            return Path(entry["installPath"])
        except (LookupError, TypeError, AttributeError):
            return None
    return None


def _copilot_plugin(home: Path) -> Path | None:
    """The plugin folder Copilot CLI reads the skills from."""
    copilot = Path(os.environ.get("COPILOT_HOME") or home / ".copilot")
    settings = _read_json(copilot / "settings.json")
    try:
        enabled = settings.get("enabledPlugins", {})
        key = next(k for k, on in enabled.items() if k.startswith(f"{PLUGIN}@") and on)
        name = key.split("@", 1)[1]
        source = settings["extraKnownMarketplaces"][name]["source"]
        if source.get("source") == "directory":
            # Loaded live from the marketplace folder; nothing is copied.
            # Copilot's own manifest first, then the Claude-compatible one.
            root = Path(source["path"])
            for manifest in (".github/plugin", ".claude-plugin"):
                listing = _read_json(root / manifest / "marketplace.json")
                plugins = listing.get("plugins")
                for entry in plugins if isinstance(plugins, list) else []:
                    if isinstance(entry, dict) and entry.get("name") == PLUGIN:
                        return root / entry["source"]
            return None
        return copilot / "installed-plugins" / name / PLUGIN
    except (StopIteration, LookupError, TypeError, AttributeError):
        return None


def candidates(name: str, home: Path | None = None) -> list[Path]:
    """
    Every place skill ``name`` is looked for, in order.

    A ``~/.claude/skills`` link comes first: Claude Code loads it over the
    plugin's copy, so the driver runs the same script as the slash command.
    """
    home = home or Path.home()
    found = [home / ".claude/skills" / name]
    for plugin in (_claude_plugin(home), _copilot_plugin(home)):
        if plugin is not None and plugin / "skills" / name not in found:
            found.append(plugin / "skills" / name)
    return found


def skill_dir(name: str, home: Path | None = None) -> Path:
    """
    The first candidate holding ``SKILL.md``; the link path when none does.

    Callers gate on ``(skill_dir(...) / script).is_file()``, so an absent skill
    still reads as absent.
    """
    places = candidates(name, home)
    return next((p for p in places if (p / "SKILL.md").is_file()), places[0])
