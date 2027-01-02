"""Checks String Catalogs given as arguments. Used by check-localization.sh."""
import json
import re
import sys

# The languages the app ships in. English is the development language; a catalog entry
# without an English value uses its key as the English text.
LOCALES = ["en"]
STATES = {"translated", "needs_review"}

# The app's name (issue #183; docs/design/release-1.1.md, section 35; plan decision 64): a sentence
# in the interface's catalogs (Settings, the guide, the Honesty screen, the Welcome screen, the
# camera's sheets, the viewer and Photo Details) names the app "Photivra Nope Camera", then "the
# app". "nope." stays only as the wordmark, the name under the icon, and inside a quoted Siri
# phrase or permission prompt. The wordmark and the camera's branding are not catalog strings.
#
# Issue #227 (docs/design/release-1.1-final.md, section 10) applies the rule to the catalogs in
# App/Shared/ too: Siri and Shortcuts answers, Shortcuts action descriptions, the Live Activity and
# the control. Their keys stay as the code looks them up, so there the rule reads the English text
# a person sees: the English value where the entry has one, the key where it hasn't. Its three
# exceptions are the control's name ("Open nope.", decision 100, and "Open nope. in Video", issue #22), a quoted Siri phrase (the
# pattern below) and the permission prompts, which are in App/NopeApp/InfoPlist.xcstrings and
# name the app as iOS lists it, outside the rule.
NAME_RULE_DIRS = ("App/NopeUIResources/", "App/Shared/")
# The folders where a key that differs from its English value is not itself shown.
NAME_RULE_SHOWN_TEXT_DIRS = ("App/Shared/",)
# Text that may hold "nope.": the site's address, and a quoted Siri phrase (“Take a photo with nope.”).
NAME_ALLOWED_PATTERNS = [re.compile(r"nope\.photivra\.com"), re.compile(r"“[^”]*nope\.[^”]*”")]
# Strings that keep "nope." by the allowed list, each with its reason, by folder.
NAME_ALLOWED_KEYS = {
    "App/NopeUIResources/": {
        # The name under the icon: these send the person to the app's page in the system Settings
        # app, or name a permission there, where iOS lists the app as "nope.".
        "To take photos, turn on camera access for nope. in the Settings app.",
        "Not saved: nope. isn't allowed to add photos. You can allow it in the Settings app.",
        "Reason: nope. isn't allowed to add photos.",
        "Location access is off for nope., so photos and videos can't include a location. To add one, allow location access in Settings.",
        "Location stays off, because location access isn't allowed for nope. You can allow it in Settings.",
        # The wordmark itself, not the app: Show Logo's note (issue #449), as the maintainer approved it.
        "The nope. mark etched into the metal, where there is room.",
        # The guide is "Quick Start" (issue #237; docs/design/release-1.1-final.md, section 15):
        # its name no longer holds "nope.", so no string of it needs an exception here.
    },
    "App/Shared/": {
        # The control's name, in Control Center and on the Lock Screen, beside the app's icon like
        # the Home Screen name (issue #227, decision 100 (a)).
        "Open nope.",
        "Open nope. in Video",
    },
}


def texts(key, entry):
    """The key and every English value of an entry."""
    return [key] + english_values(entry)


def shown_texts(key, entry):
    """The English text a person sees: the English values, or the key where there are none."""
    return english_values(entry) or [key]


def english_values(entry):
    """Every English value of an entry: its string unit, variations and substitutions."""
    localization = entry.get("localizations", {}).get("en", {})
    values = []
    if "stringUnit" in localization:
        values.append(localization["stringUnit"].get("value", ""))
    values.extend(unit.get("value", "") for unit in variation_units(localization))
    for substitution in localization.get("substitutions", {}).values():
        values.extend(unit.get("value", "") for unit in variation_units(substitution))
    return values


def names_app_as_nope(key, entry, rule_dir):
    """Whether a string in a folder of the name rule says "nope." outside the allowed list."""
    if key in NAME_ALLOWED_KEYS.get(rule_dir, set()):
        return False
    candidates = shown_texts(key, entry) if rule_dir in NAME_RULE_SHOWN_TEXT_DIRS else texts(key, entry)
    for text in candidates:
        for pattern in NAME_ALLOWED_PATTERNS:
            text = pattern.sub("", text)
        if re.search(r"(?<![\w.])nope\.", text):
            return True
    return False


def name_rule_dir(path):
    """The folder of the name rule that holds a catalog, or None."""
    normalized = path.replace("\\", "/")
    return next((part for part in NAME_RULE_DIRS if part in normalized), None)


def variation_units(localization):
    """Every string unit under a localization's variations (plural or device), at any depth."""
    units = []
    for cases in localization.get("variations", {}).values():
        for case in cases.values():
            if "stringUnit" in case:
                units.append(case["stringUnit"])
            units.extend(variation_units(case))
    return units


failures = []
for path in sys.argv[1:]:
    with open(path, encoding="utf-8") as handle:
        catalog = json.load(handle)
    for key, entry in catalog.get("strings", {}).items():
        if entry.get("shouldTranslate") is False:
            continue
        rule_dir = name_rule_dir(path)
        if rule_dir and names_app_as_nope(key, entry, rule_dir):
            failures.append(f"{path}: '{key}' says \"nope.\"; a sentence names the app \"Photivra Nope Camera\", then \"the app\"")
        if not entry.get("comment", "").strip():
            failures.append(f"{path}: '{key}' has no translator comment")
        localizations = entry.get("localizations", {})
        for locale in sorted(set(localizations) - set(LOCALES)):
            failures.append(f"{path}: '{key}' has a {locale} translation; only {', '.join(LOCALES)} ships")
        for locale in LOCALES:
            localization = localizations.get(locale, {})
            unit = localization.get("stringUnit")
            # App Shortcuts phrases (AppShortcuts.xcstrings) are string sets: one or more
            # phrases per language, all with the same state.
            string_set = localization.get("stringSet")
            if "variations" in localization:
                # Plural (or device) variations: every case needs a value and a reviewed state.
                units = variation_units(localization)
                if not units or not all(u.get("value", "").strip() for u in units):
                    failures.append(f"{path}: '{key}' has no {locale} value")
                elif not all(u.get("state") in STATES for u in units):
                    failures.append(f"{path}: '{key}' in {locale} has a variation that is not translated or needs_review")
                continue
            if locale == "en" and unit is None and string_set is None:
                continue  # The key itself is the English text.
            values = [unit.get("value", "")] if unit is not None else (string_set or {}).get("values", [])
            state = (unit if unit is not None else string_set or {}).get("state")
            if not values or not all(value.strip() for value in values):
                failures.append(f"{path}: '{key}' has no {locale} value")
                continue
            if state not in STATES:
                failures.append(f"{path}: '{key}' in {locale} has state '{state}'")

if failures:
    print("\n".join(f"localization: {failure}" for failure in failures))
    sys.exit(1)
print(f"localization checks passed ({len(sys.argv) - 1} catalogs)")
