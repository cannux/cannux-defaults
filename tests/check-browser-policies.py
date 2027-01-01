#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Checks the browser policies in settings/browsers (decision 0010).

The browsers ignore a policy file that isn't valid JSON, and ignore a misspelt policy, so a
mistake here would silently leave telemetry on or Google as the search engine. Run from the
repository's top directory.
"""
import json
import pathlib
import re
import sys

top = pathlib.Path(__file__).resolve().parent.parent
browsers = top / "settings" / "browsers"
errors = []


def load(path):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        errors.append(f"{path.relative_to(top)}: {e}")
        return {}


def expect(name, got, want):
    if got != want:
        errors.append(f"{name} is {got!r}, expected {want!r}")


QWANT = "https://www.qwant.com/?q={searchTerms}"

firefox = load(browsers / "firefox" / "policies.json").get("policies", {})
expect("Firefox DisableTelemetry", firefox.get("DisableTelemetry"), True)
expect("Firefox DisableFirefoxStudies", firefox.get("DisableFirefoxStudies"), True)
engines = firefox.get("SearchEngines", {})
expect("Firefox default search engine", engines.get("Default"), "Qwant")
added = {e.get("Name"): e for e in engines.get("Add", [])}
expect("Firefox Qwant search URL", added.get("Qwant", {}).get("URLTemplate"), QWANT)
home = firefox.get("FirefoxHome", {})
for key in ("SponsoredTopSites", "SponsoredPocket", "SponsoredStories"):
    expect(f"Firefox FirefoxHome {key}", home.get(key), False)
expect("Firefox sponsored suggestions", firefox.get("FirefoxSuggest", {}).get("SponsoredSuggestions"), False)
expect("Firefox home page", firefox.get("Homepage", {}).get("URL"), "https://www.qwant.com/")
# Debian adds a "Debian packages" search engine (debsearch.xml); Cannux removes it.
expect("Firefox removed search engines", engines.get("Remove"), ["Debian packages"])

# Firefox's encrypted DNS must go to the same Canadian Shield service as the system's DNS.
resolved = (top / "settings" / "resolved" / "50-cannux-shield.conf").read_text(encoding="utf-8")
hosts = set(re.findall(r"#([a-z0-9.-]+)", next(l for l in resolved.splitlines() if l.startswith("DNS="))))
doh = firefox.get("DNSOverHTTPS", {})
expect("Firefox DNSOverHTTPS Enabled", doh.get("Enabled"), True)
expect("Firefox DNSOverHTTPS Fallback", doh.get("Fallback"), True)
url = doh.get("ProviderURL", "")
match = re.fullmatch(r"https://([a-z0-9.-]+)/dns-query", url)
if not match or match.group(1) not in hosts:
    errors.append(f"Firefox's DoH provider {url!r} is not the system's DNS service {sorted(hosts)}")

managed = load(browsers / "chromium" / "managed" / "cannux.json")
for key in ("MetricsReportingEnabled", "UrlKeyedAnonymizedDataCollectionEnabled",
            "SpellCheckServiceEnabled", "AlternateErrorPagesEnabled"):
    expect(f"Chromium {key}", managed.get(key), False)

# The search engine and home page are recommended, not managed, so people can change them.
recommended = load(browsers / "chromium" / "recommended" / "cannux.json")
expect("Chromium search engine", recommended.get("DefaultSearchProviderSearchURL"), QWANT)
expect("Chromium new tab page", recommended.get("NewTabPageLocation"), "https://www.qwant.com/")
# Chromium's first-start preferences (in place of Debian's, which set debian.org) must agree.
first = load(browsers / "chromium" / "master_preferences")
expect("Chromium first-start home page", first.get("homepage"), recommended.get("HomepageLocation"))
expect("Chromium first-start home page is the new tab page", first.get("homepage_is_newtabpage"), False)
for key in recommended:
    if key in managed:
        errors.append(f"Chromium {key} is both managed and recommended")

if errors:
    for e in errors:
        print(f"error: {e}", file=sys.stderr)
    sys.exit(1)
print("browser policies: ok")
